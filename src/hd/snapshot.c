#include "bridge.h"
#include <windows.h>
#include <SDL3/SDL_stdinc.h>
#include <string.h>
#include <stdio.h>

#include "../shim/shim.h"
#include "../compat/race_state.h"
#include "../compat/opponents_bridge.h"
#include "../features/opponents_grid.h"
#include "../compat/native_120hz_bridge.h"
#include "HUDDRAW.H"
#include "RACERCONTROL.H"
#include "RECORDS.H"
#include "RENDERREC.H"
#include "NEARBYNET.H"
#include "MENUINPUT.H"
#include "RACESELECT.H"
#include "HUDSTATE.H"
#include "CAMERAFRAME.H"
#include "SCREENSTATE.H"
#include "RESULT.H"
#include "../compat/display_menu_bridge.h"
#include "../features/units.h"
#include "../features/frame_limit.h"
#include "../features/vsync.h"

extern BYTE g_bGamePaused, g_bForkBranchLatched, g_bRaceMessageIsPinned;
extern char g_szHudRaceMessage[256];
extern int g_nLatchedForkBranch;
extern signed char g_bMiniDash;
extern int g_nCountdownRemaining, g_nNitroCharge, g_anNitroParams[6];
extern int g_nFinishLinePosition;

/* Localized result rows can mix UTF-8 Chinese and legacy Windows-1252
 * names. Convert only invalid bytes and never split a code point on the wire. */
static size_t packet_text(char *out, size_t capacity, const char *source)
{
    size_t used = 0;
    while (*source && used + 1 < capacity) {
        const char *start = source;
        Uint32 code = SDL_StepUTF8(&source, NULL);
        size_t bytes = (size_t)(source - start);
        char encoded[4];
        if (code == SDL_INVALID_UNICODE_CODEPOINT && bytes == 1) {
            WCHAR legacy;
            if (!MultiByteToWideChar(CP_ACP, 0, start, 1, &legacy, 1)) break;
            bytes = (size_t)(SDL_UCS4ToUTF8(legacy, encoded) - encoded);
            start = encoded;
        }
        if (used + bytes >= capacity) break;
        memcpy(out + used, start, bytes);
        used += bytes;
    }
    out[used] = 0;
    return used;
}

/* Append whole records. The reader (godot/core.gd) receives value copies,
 * never game pointers. Positions are the simulation's nZ and 24.8 lane/rise. */
enum {
    BACK = 12, AHEAD = 72, MAX_OBJECTS = 128,
    WORDS = 24 + RR_FIELD_MAX_SLOTS * 40 + MAX_OBJECTS * 12 + (BACK + AHEAD + 1) * 40 + 76
};
typedef struct {
    int32_t words[WORDS];
    int used;
} Packet;
#define APPEND(p, ...) do { \
    const int32_t fields[] = { __VA_ARGS__ }; \
    memcpy((p)->words + (p)->used, fields, sizeof fields); \
    (p)->used += (int)(sizeof fields / sizeof fields[0]); \
} while (0)

/* A branch choice is latched AFTER the far renderer has populated most
 * tiles in a split. bChannel alone therefore describes a stale choice. */
static int active_branch(const struct RingSegment *segment)
{
    if (segment->bBranchCount != 2) return 0;
    return g_bForkBranchLatched ? g_nLatchedForkBranch == 1 : segment->bChannel == 1;
}

static int lane_on_screen(int lane, const BYTE *tile)
{
    if (!tile) return lane;
    const struct RoadTile *t = (const struct RoadTile *)tile;
    const struct RingSegment *s = t->pSegment;
    if (s && s->bBranchCount == 2) {
        int side = (t == s->apTiles[1]) - active_branch(s);
        return lane + side * s->nBranchGap * 256;
    }
    return lane;
}

static void add_bike(Packet *out, int index, const struct Racer *b)
{
    const struct Rider *r = b->pRider;
    const struct RiderStats *stats = r->pStats;
    APPEND(out, index, b == g_pPlayerRacer, b == g_pCopRacer, stats ? stats->bBikeType : b->bBikeClass,
           b->nZ, lane_on_screen(b->nLane, b->pTile), b->nRise, b->nSpeed, b->nSteerLean, b->nLeanLimit,
           b->nLean, b->nHeading, b->nHeight, b->nDriveLevel, b->nBrakeMax, b->nGear,
           b->nRpm, b->nMountState, b->nBikeHealth, b->nBikeHealthMax, b->bFlags, b->bSkid,
           r->nZ, lane_on_screen(r->nLane, r->pTile), r->nRise, r->nWeapon, r->bAnimSeq, r->bAnimFrame, r->nAttack,
           r->nPlace, stats ? stats->nHealth : 0, stats ? stats->nHealthMax : 0,
           r->pSpec ? r->pSpec->bBikerId : -1, b->nGroundContact, b->nLateralSpeed,
           r->nTravelHeading, r->nHeight, r->nFinishDistance, r->nSpeed, b->nVerticalSpeed);
}

static void add_tile(Packet *out, const struct RingSegment *segment)
{
    int channel = active_branch(segment);
    const struct RoadTile *t = segment->apTiles[channel];
    const struct RoadTile *alt = segment->apTiles[1 - channel];
    const struct SceneryList *s = &t->scenery;
    APPEND(out, segment->nPosition, t->nCurve, t->nGrade, t->nElevation, t->nCenter,
           t->anRoadEdge[0], t->anRoadEdge[1], t->anOuterEdge[0], t->anOuterEdge[1],
           t->bLeftLanes, t->bRightLanes, t->bShape, t->bLaneFlags, t->bEventType,
           t->bEventFlags, t->bRailFlags, t->bRailInset, t->bEventParam,
           segment->bBranchCount, channel, alt->nCenter, alt->anRoadEdge[0], alt->anRoadEdge[1],
           t->bHazardCount, t->aHazard[0].bShape, t->aHazard[0].nLane,
           t->aHazard[1].bShape, t->aHazard[1].nLane, s->bShape, s->bCount,
           s->anLane[0], s->anLane[1], s->anLane[2], s->anLane[3], s->bBoxCount,
           t->aHazard[0].bKind, t->aHazard[1].bKind, segment->nBranchSpread, segment->nForkEvent,
           segment->nBranchGap);
}

static bool send_race(void)
{
    static DWORD last_frame;
    static bool racing;
    static int last_paused, last_dash, last_state, last_count, last_z, last_lane, last_pin;
    struct Racer *hero = g_pPlayerRacer;
    if (!g_dwRaceLoopActive || !hero || !hero->pRider) {
        racing = false;
        return false;
    }
    struct Rider *rider = hero->pRider;
    const struct RoadTile *base = (const struct RoadTile *)(rider->pTile ? rider->pTile : hero->pTile);
    if (!base || !base->pSegment) return false;
    if (racing && last_frame == g_dwFrameCounter && last_paused == g_bGamePaused &&
        last_dash == g_bMiniDash && last_state == g_nGameRaceState && last_count == g_nCountdownRemaining &&
        last_z == rider->nZ && last_lane == rider->nLane && last_pin == g_bRaceMessageIsPinned)
        return true;
    last_z = rider->nZ;
    last_lane = rider->nLane;
    last_pin = g_bRaceMessageIsPinned;
    last_frame = g_dwFrameCounter;
    last_paused = g_bGamePaused;
    last_dash = g_bMiniDash;
    last_state = g_nGameRaceState;
    last_count = g_nCountdownRemaining;
    racing = true;

    Packet p;
    p.used = 0;
    APPEND(&p, 2, g_dwFrameCounter, g_bCurrentCourseIndex, g_abLocalPlayer[PLAYER_LEVEL],
           g_nCountdownRemaining, g_bGamePaused, g_nGameRaceState, g_dwInputMask,
           g_nMaxRacerCount, g_bMiniDash, g_nNitroCharge, g_anNitroParams[4],
           g_nFinishLinePosition, g_nCameraZ, g_nCameraX, g_nRoadScroll, rr95_native120_active(),
           g_HudGaugeState.bPlace, g_abLocalPlayer[PLAYER_BIKE], g_abLocalPlayer[PLAYER_CHARACTER],
           0, 0, BACK + AHEAD + 1, g_HudGaugeState.bNitroGauge);
    /* Expanded grids replace the stock arrays, including slot zero. Count
     * the whole starting field but draw only bikes inside the road window.
     * Keep the player's record even when the rider is away from the bike. */
    int field = 0;
    int slots = rr95_field.nSlots;
    if (slots < 1 || slots > RR_FIELD_MAX_SLOTS) return false;
    for (int i = 0; i < slots; ++i) {
        const struct Racer *b = rr95_field.apBikes[i];
        if (!b || !b->pRider) continue;
        if (i != RR95_FIELD_COP) ++field;
        if (b != hero) {
            if (!b->pTile || !b->bInWorld) continue;
            int64_t distance = (int64_t)b->nZ - base->pSegment->nPosition;
            if (distance < -BACK * 256 || distance > AHEAD * 256) continue;
        }
        add_bike(&p, i, b);
        p.words[20]++;
    }
    p.words[8] = field + 1; /* The HUD omits the reserved police slot. */
    if (g_pEntityList) {
        for (ObjNode *node = g_pEntityList->pHead->pNext;
             node && node != g_pEntityList->pTail && p.words[21] < MAX_OBJECTS; node = node->pNext) {
            const struct Entity *a = (const struct Entity *)node;
            int kind = a->dwKind;
            if (kind != NEARBY_TRAFFIC && kind != NEARBY_HAZARD && !(kind & NEARBY_LIGHTS)) continue;
            int art = 0, direction = 0, state = 0, id = 0;
            if (kind == NEARBY_TRAFFIC) {
                const struct TrafficVehicle *v = (const struct TrafficVehicle *)node;
                art = v->bArtType;
                direction = v->dwDirection;
                id = v->nNetId;
                state = v->bHit;
            } else if (kind == NEARBY_HAZARD) {
                const struct HazardActor *h = (const struct HazardActor *)node;
                art = h->nKind;
                direction = h->nDirection;
                id = h->wId;
                state = h->nState;
            } else {
                const struct TrafficLight *light = (const struct TrafficLight *)node;
                art = light->bSpan;
                direction = light->dwLightKind;
                id = light->wId;
                state = light->nPhase;
            }
            APPEND(&p, kind, id, art, direction, state, a->nZ, lane_on_screen(a->nLane, a->pTile), a->nRise, a->nHeading,
                   (kind == NEARBY_TRAFFIC || kind == NEARBY_HAZARD) ? a->nSpeed : 0, a->bAnimSeq,
                   a->bAnimFrame);
            p.words[21]++;
        }
    }
    const struct RingSegment *segment = base->pSegment;
    for (int i = 0; i < BACK; ++i) segment = segment->pPrev;
    for (int i = -BACK; i <= AHEAD; ++i, segment = segment->pNext) add_tile(&p, segment);
    struct {
        int32_t opponent_health, units;
        char rival[40], pinned[256];
    } hud = {g_HudGaugeState.bOpponentHealthBar, rr95_units_choice(), {0}, {0}};
    packet_text(hud.rival, sizeof hud.rival, g_szRivalName);
    if (g_bRaceMessageIsPinned && !g_bGamePaused)
        packet_text(hud.pinned, sizeof hud.pinned, g_szHudRaceMessage);
    memcpy(p.words + p.used, &hud, sizeof hud);
    rr_hd_send(p.words, (uint32_t)p.used * sizeof(int32_t) + sizeof hud);
    return true;
}

extern DWORD g_adwBikePrices[15];
extern BYTE g_abBikeTypeTable[RACER_SLOT_COUNT * LEVEL_COUNT];
extern WORD g_awStartingCash[9];
char __fastcall CharacterToRacerIndex(char character);
extern char g_szTrackDisplayBuf[128];
BYTE __fastcall TranslateControlId(DWORD id);

static void menu_info(RRHDMenu *menu, RRHDPanel *p)
{
    menu->screen = shim_mci_overlay_playing() ? -2 : g_dwCurrentScreen;
    menu->focus = g_pFocusedDialogItem ? (int)g_pFocusedDialogItem->dwCtrlId : -1;
    menu->popup = g_bPopupBoxVisible;
    menu->level = g_abLocalPlayer[PLAYER_LEVEL];
    menu->course = g_abLocalPlayer[PLAYER_COURSE];
    menu->bike = g_abLocalPlayer[PLAYER_BIKE];
    menu->character = g_abLocalPlayer[PLAYER_CHARACTER];
    menu->view_flags = rr95_hd_view_flags();
    menu->frame_limit = (uint16_t)rr95_frame_limit_choice();
    menu->vsync = rr95_vsync_enabled();

    int screen = menu->screen;
    if (menu->popup || !g_pLocaleStrings || !g_pFocusedDialogItem) return;
    if (!(screen == 9 || screen == 10 || screen == 14 || screen == 15 || screen == 16 ||
          (screen >= 20 && screen <= 25) || screen == 27 || (screen >= 28 && screen <= 34))) return;
    p->mode = (int)g_dwGameMode;
    p->units = rr95_units_choice();
    memcpy(&p->cash, g_abLocalPlayer + PLAYER_CASH, sizeof p->cash);
    p->place = g_abLocalPlayer[PLAYER_FINISH_PLACE];
    p->focus = -1;
    p->bike = screen == 24 ? TranslateControlId(g_aMenuScreens[24].nTextId) : menu->bike;
    if (p->bike >= 0 && p->bike < 15) p->price = (int)g_adwBikePrices[p->bike];
    const char *player = GetPlayerDisplayName();
    if (player) packet_text(p->player, sizeof p->player, player);
    packet_text(p->status, sizeof p->status, g_szTrackDisplayBuf);
    DWORD help = g_pFocusedDialogItem->dwHelpId;
    DWORD reply = 0;
    if (screen == 24) {
        /* OnBuyBike disables Buy and gives Exit one of three result help
         * IDs. The corresponding full message immediately precedes the ID. */
        bool result = g_aMenuScreens[24].pControls && !g_aMenuScreens[24].pControls[0].bEnabled &&
                      (help == 186 || help == 188 || help == 190);
        bool sold = result && help == 190;
        reply = result ? help : 0;
        help = result ? help - 1 : (DWORD)g_aMenuScreens[24].nTextId;
        if (sold) {
            snprintf(p->status, sizeof p->status, "购车后余额  $%u", (unsigned)p->cash);
        } else if (menu->bike >= 0 && menu->bike < 15) {
            unsigned trade = g_adwBikePrices[menu->bike] >> 1;
            unsigned funds = trade + (unsigned)p->cash;
            if (reply == 186 && (unsigned)p->price > funds) {
                snprintf(p->status, sizeof p->status, "可用金额  $%u     还差  $%u", funds, (unsigned)p->price - funds);
            } else {
                snprintf(p->status, sizeof p->status, "旧车折价  $%u     可用金额  $%u", trade, funds);
            }
        }
    } else if (screen >= 28 && screen <= 33) {
        help = g_aMenuScreens[screen].nTextId;
        /* The 3D results page titles the ordinary win by place. Keep the
         * distinct message for completing the last course on the last level. */
        if (screen == MENU_SCREEN_WIN && help == 178) help = 0;
    }
    if (help && help < 512 && g_pLocaleStrings[help]) {
        size_t used = packet_text(p->message, sizeof p->message, g_pLocaleStrings[help]);
        if (reply && g_pLocaleStrings[reply])
            packet_text(p->message + used, sizeof p->message - used, g_pLocaleStrings[reply]);
    }

    const MenuScreenState *s = &g_aMenuScreens[screen];
    if (!s->pControls || s->nCount <= 0 || s->nCount > 26) return;
    for (int i = 0; i < s->nCount; ++i) {
        const MenuControl *control = &s->pControls[i];
        if (!control->dwCtrlId) continue;
        RRHDChoice *choice = &p->choices[p->count];
        if (control == g_pFocusedDialogItem) p->focus = p->count;
        choice->id = control->dwCtrlId;
        choice->flags = control->bEnabled ? 1 : 0;
        if (screen == MENU_SCREEN_BULLETIN && control->dwCtrlId >= CONTROL_CITY &&
            control->dwCtrlId <= CONTROL_PCH &&
            (g_abLocalPlayer[PLAYER_COURSES_WON] & (1u << (control->dwCtrlId - CONTROL_CITY))))
            choice->flags |= 2;
        choice->x = control->nX;
        choice->y = control->nY;
        choice->w = control->nW;
        choice->h = control->nH;
        if (screen == 14 && control->nNextScreen >= 1 && control->nNextScreen <= 8 &&
            menu->level >= 0 && menu->level < LEVEL_COUNT) {
            int racer = CharacterToRacerIndex((char)control->nNextScreen);
            if (racer >= 0 && racer < RACER_SLOT_COUNT)
                choice->bike = g_abBikeTypeTable[racer * LEVEL_COUNT + menu->level];
            choice->price = g_awStartingCash[control->nNextScreen];
        } else if (control->dwHelpId >= 128 && control->dwHelpId <= 142) {
            choice->bike = TranslateControlId(control->dwHelpId);
            choice->price = g_adwBikePrices[choice->bike];
        }
        const char *label = rr95_display_menu_text(control->dwCtrlId);
        if (label) packet_text(choice->label, sizeof choice->label, label);
        p->count++;
    }
    if (p->focus == -1) p->count = 0;
}

void rr_hd_start(void)
{
    rr_hd_open(send_race, menu_info, rr95_hd_set_view_flags);
}

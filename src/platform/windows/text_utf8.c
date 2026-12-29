/* GDI's A text functions use the selected font's charset, even when the
 * process uses UTF-8. Measure and draw with the same Unicode font. */
#include "../../shim/shim.h"
#include "../../shim/shim_gdi.h"
#include <stdlib.h>
#include <string.h>

typedef struct {
    WCHAR text[2048 + 4]; /* DrawTextEx may append an ellipsis. */
    HFONT font;
    HGDIOBJ previous;
} TextRun;

static int begin_run(TextRun *run, HDC dc, const char *text, int bytes)
{
    run->font = NULL;
    if (!text) {
        run->text[0] = 0;
        return 0;
    }
    if (bytes < 0) bytes = (int)strlen(text);
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, bytes, run->text, 2048);
    /* Some game calls supply a byte prefix ending inside a character. */
    for (int trim = 1; !count && trim <= 3 && trim < bytes; ++trim) {
        unsigned char tail = (unsigned char)text[bytes - trim];
        if (tail < 0x80) break;
        if (tail < 0xc2) continue;
        count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, bytes - trim, run->text, 2048);
        break;
    }
    /* Single-byte symbols and the original western rider names. */
    if (!count) count = MultiByteToWideChar(1252, 0, text, bytes, run->text, 2048);
    run->text[count] = 0;
    for (int i = 0; i < count; ++i) {
        if (run->text[i] < 0x3000) continue;
        LOGFONTA lf;
        if (!GetObjectA(GetCurrentObject(dc, OBJ_FONT), sizeof lf, &lf)) break;
        lf.lfHeight = -MulDiv(abs((int)lf.lfHeight), 2, 3);
        lf.lfWidth = 0;
        lf.lfCharSet = GB2312_CHARSET;
        lf.lfWeight = FW_SEMIBOLD;
        strcpy(lf.lfFaceName, "Microsoft YaHei");
        run->font = CreateFontIndirectA(&lf);
        if (run->font) run->previous = SelectObject(dc, run->font);
        break;
    }
    return count;
}

static void end_run(TextRun *run, HDC dc)
{
    if (!run->font) return;
    SelectObject(dc, run->previous);
    DeleteObject(run->font);
}

static BOOL WINAPI shim_GetTextExtentPoint32A(HDC dc, LPCSTR text, int bytes, LPSIZE size)
{
    TextRun run;
    int count = begin_run(&run, dc, text, bytes);
    BOOL ok = GetTextExtentPoint32W(dc, run.text, count, size);
    end_run(&run, dc);
    return ok;
}
SHIM_IMPORT(GetTextExtentPoint32A, 16);

BOOL WINAPI rr95_gdi_TextOutA(HDC dc, int x, int y, LPCSTR text, int bytes)
{
    TextRun run;
    int count = begin_run(&run, dc, text, bytes);
    BOOL ok = TextOutW(dc, x, y, run.text, count);
    end_run(&run, dc);
    return ok;
}

int WINAPI rr95_gdi_DrawTextExA(HDC dc, LPSTR text, int bytes, LPRECT rect, UINT format, LPDRAWTEXTPARAMS params)
{
    TextRun run;
    int count = begin_run(&run, dc, text, bytes);
    int height = DrawTextExW(dc, run.text, count, rect, format, params);
    end_run(&run, dc);
    return height;
}

int WINAPI rr95_gdi_DrawTextA(HDC dc, LPCSTR text, int bytes, LPRECT rect, UINT format)
{
    return rr95_gdi_DrawTextExA(dc, (LPSTR)text, bytes, rect, format, NULL);
}

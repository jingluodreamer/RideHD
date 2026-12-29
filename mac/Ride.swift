// Build from this directory with: swift Ride.swift && iconutil -c icns Ride.iconset
import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let icons = root.appendingPathComponent("Ride.iconset")
try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    let values = [16,8,0].map { CGFloat(hex >> $0 & 255)/255 } + [alpha]
    return CGColor(colorSpace: rgb, components: values)!
}

func outline(_ draw: (CGMutablePath) -> Void) -> CGPath {
    let p = CGMutablePath()
    draw(p)
    return p
}

extension CGMutablePath {
    func m(_ x: CGFloat,_ y: CGFloat) { move(to: CGPoint(x:x, y:y)) }
    func l(_ x: CGFloat,_ y: CGFloat) { addLine(to: CGPoint(x:x, y:y)) }
    func c(_ a:CGFloat,_ b:CGFloat,_ d:CGFloat,_ e:CGFloat,_ x:CGFloat,_ y:CGFloat) {
        addCurve(to: CGPoint(x:x, y:y), control1: CGPoint(x:a,y:b), control2: CGPoint(x:d,y:e))
    }
    func q(_ a:CGFloat,_ b:CGFloat,_ x:CGFloat,_ y:CGFloat) {
        addQuadCurve(to: CGPoint(x:x, y:y), control: CGPoint(x:a,y:b))
    }
}

func paint(_ ctx: CGContext, _ n: Int) {
    let small = n <= 48
    func fill(_ p: CGPath, _ ink: Int, _ alpha: CGFloat = 1) {
        ctx.setFillColor(color(ink,alpha)); ctx.addPath(p); ctx.fillPath()
    }
    func line(_ p: CGPath, _ ink: Int, _ width: CGFloat, _ alpha: CGFloat = 1) {
        ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.setStrokeColor(color(ink,alpha)); ctx.setLineWidth(width)
        ctx.addPath(p); ctx.strokePath()
    }
    func grad(_ p: CGPath, _ inks: [Int], _ from: CGPoint, _ to: CGPoint) {
        let g = CGGradient(colorsSpace: rgb, colors: inks.map { color($0) } as CFArray, locations: nil)!
        ctx.saveGState(); ctx.addPath(p); ctx.clip()
        ctx.drawLinearGradient(g, start: from,end: to,options: [.drawsBeforeStartLocation,.drawsAfterEndLocation])
        ctx.restoreGState()
    }
    func ramp(_ p:CGPath, _ colors:[Int]) {
        let b = p.boundingBoxOfPath
        grad(p,colors,CGPoint(x:b.midX,y:b.minY), CGPoint(x:b.midX,y:b.maxY))
    }
    func disk(_ x:CGFloat, _ y:CGFloat, _ r:CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2), transform:nil)
    }
    let dark = 0x11151c, gold = 0xffc400, white = 0xfffbee
    let base = outline { p in
        p.m(392,100); p.l(632,100); p.c(746,100,795,109,843,146); p.c(904,193,924,247,924,392)
        p.l(924,632); p.c(924,777,904,831,843,878); p.c(795,915,746,924,632,924)
        p.l(392,924); p.c(278,924,229,915,181,878); p.c(120,831,100,777,100,632)
        p.l(100,392); p.c(100,247,120,193,181,146); p.c(229,109,278,100,392,100)
        p.closeSubpath()
    }
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width:0, height:-14*CGFloat(n)/1024),blur:24*CGFloat(n)/1024,color:color(0x000000,0.38))
    fill(base,0x101216)
    ctx.restoreGState()
    ramp(base,[0x454c58,0x222833,0x12151a,0x232630])
    ctx.saveGState(); ctx.addPath(base); ctx.clip()
    if !small {
        line(base,0xffffff,9,0.13)
        fill(outline { p in p.m(40,545); p.l(960,55); p.l(960,204); p.l(40,591) }, 0x9fabc3,0.052)
        fill(outline { p in p.m(70,778); p.l(993,331); p.l(993,391); p.l(70,797) },0x0a0f1e,0.23)
        fill(outline { p in p.m(70,850); p.l(946,554); p.l(946,569) },0xffbd00,0.18)
    }
    ctx.translateBy(x: 512, y: 524)
    ctx.rotate(by:-0.185)
    ctx.translateBy(x:-512,y:-512)
    if !small {
        fill(outline { p in p.m(70,357); p.l(442,321); p.l(398,348) }, 0xffca0a,0.65)
        fill(outline { p in p.m(110,409); p.l(330,385); p.l(294,407) }, 0xffffff,0.76)
        fill(outline { p in p.m(128,432); p.l(291,427); p.l(276,438) }, 0xffffff,0.30)
        fill(outline { p in p.m(40,561); p.l(303,532); p.l(277,561) }, gold,0.85)
        fill(outline { p in p.m(88,595); p.l(258,579); p.l(242,596) }, gold,0.46)
    }

    // Wheels, axle and swingarm
    for x in [CGFloat(281),CGFloat(725)] {
        let y:CGFloat = 659
        let tire = disk(x,y,113)
        fill(tire,0x0b0d13)
        line(tire,0x89909b,small ? 15:5)
        line(disk(x,y,84),gold,small ? 29:14)
        if !small {
            line(disk(x,y,72),0x5e6774,4)
            for i in 0..<5 {
                ctx.saveGState()
                ctx.translateBy(x:x,y:y); ctx.rotate(by:CGFloat(i) * .pi * 2 / 5)
                fill(outline { p in p.m(-9,0); p.l(-18,-72); p.l(1,-72); p.l(11,2) },0x535d6a)
                ctx.restoreGState()
            }
            fill(disk(x,y,42),0x151c27); line(disk(x,y,35),0xc0c6cb,8)
        }
    }
    line(outline {p in p.m(281,659); p.l(460,631)},dark,46)
    ramp(outline {p in p.m(270,646); p.l(457,604); p.l(452,656); p.l(271,674)},[0xd4dbe0,0x757c88])
    line(outline {p in p.m(646,454); p.l(725,659)},dark,54)
    line(outline {p in p.m(646,454); p.l(725,659)},0xe1e4e2,26)
    if !small { line(outline {p in p.m(688,551); p.l(725,659)},0xffac04,22) }
    for x in [CGFloat(281),CGFloat(725)] {
        fill(disk(x,659,20),0x404754)
        fill(disk(x,659,10),white)
    }

    // Rider
    let suit = outline {p in
        p.m(303,439); p.q(306,410,359,366); p.c(406,299,464,257,557,277)
        p.q(598,278,618,303); p.l(585,362); p.l(504,386); p.l(424,445)
        p.l(368,471); p.l(324,471); p.closeSubpath()
    }
    line(suit,dark,22); ramp(suit,[white,0xd7dce1,0x959eae])
    fill(outline {p in
        p.m(332,434); p.c(403,337,473,328,519,342);p.l(466,422); p.l(395,466)
    },0x252b37)
    fill(outline {p in p.m(375,376); p.q(434,277,554,297);p.q(469,305,432,350) },gold)
    let helmet = outline { p in
        p.m(551,297); p.c(545,232,585,195,643,202)
        p.c(690,206,717,242,717,279); p.l(701,312); p.l(690,356); p.q(677,365,639,355)
        p.l(582,329); p.q(554,318,551,297)
    }
    line(helmet,dark,21); ramp(helmet,[0xfff9af,0xffce00,0xff9300])
    fill(outline {p in p.m(638,278);p.l(717,257);p.l(725,279);p.l(700,315);p.l(660,319);p.l(635,298) },dark)
    if !small {
        fill(outline {p in p.m(652,283);p.l(706,269);p.l(693,283);p.l(655,291) },0xc2ddf1)
        fill(outline {p in p.m(566,266);p.q(578,205,647,216);p.q(609,222,591,252) },white)
        fill(disk(612,299,13),0x232835); fill(disk(612,299,6),0x878b8e)
    }

    // Bodywork
    let bike = outline {p in
        p.m(180,423); p.l(292,433); p.l(340,461); p.l(432,455)
        p.q(481,390,561,406); p.l(630,422); p.l(662,413)
        p.l(663,380); p.q(717,397,772,469); p.q(784,484,776,502)
        p.l(663,517); p.l(587,661); p.q(578,681,543,682)
        p.l(414,682); p.l(386,587); p.l(331,516); p.l(233,472); p.closeSubpath()
    }
    line(bike,dark,22); ramp(bike,[0xffec70,0xffca03,0xffb900,0xf58a00])
    fill(outline {p in p.m(430,655);p.l(527,605);p.l(638,594);p.l(589,673);p.l(462,678) },0xcc4803)
    fill(outline { p in p.m(483,621); p.l(571,488); p.l(705,467); p.l(608,527); p.l(570,580) }, dark)
    fill(outline { p in p.m(477,646);p.l(613,533);p.l(586,588) },white)
    fill(outline { p in p.m(662,413);p.l(655,364);p.q(700,369,739,431);p.l(685,411) },0x9baabc)
    fill(outline { p in p.m(655,364);p.q(700,369,739,431);p.q(690,390,659,386) },white)
    fill(outline { p in p.m(694,469); p.l(762,461); p.l(773,485); p.l(709,490) },white)
    fill(outline { p in p.m(195,433);p.l(284,442);p.l(332,478);p.l(251,463) },white)
    fill(outline { p in p.m(331,510);p.l(494,542);p.l(455,657);p.l(402,656) },dark)
    let fender = outline {p in p.m(628,594); p.q(699,470,819,559); p.q(697,532,628,594)}
    line(fender,dark,10); fill(fender,gold)
    let arm = outline { p in
        p.m(529,299);p.q(564,287,581,326); p.l(564,372); p.l(642,400)
        p.l(662,433);p.l(626,442);p.l(481,410);p.q(468,403,478,377);p.closeSubpath()
    }
    line(arm,dark,17);ramp(arm,[white,0xc7cfd7])
    fill(outline {p in p.m(602,382);p.l(648,392);p.l(679,416);p.q(671,441,651,448);p.l(594,435)},dark)
    fill(outline {p in p.m(487,387);p.l(544,326);p.l(548,354);p.l(518,383);p.l(563,413);p.l(493,404)},gold)
    let leg = outline { p in
        p.m(315,439);p.q(349,405,400,411); p.l(506,467);p.q(543,487,513,521)
        p.l(424,583);p.l(451,605);p.l(438,627);p.l(342,616);p.l(339,586)
        p.l(425,517);p.l(324,486);p.q(300,473,315,439)
    }
    line(leg,dark,18); ramp(leg,[0x444f61,0x1d222d,0x0b1019])
    fill(outline {p in p.m(323,455);p.l(355,432);p.l(472,488);p.l(433,486) },0xe6e8e9)
    fill(outline {p in p.m(359,579);p.l(480,500);p.l(463,523);p.l(394,577) },gold)
    if !small {
        fill(outline {p in p.m(339,590);p.l(451,605);p.l(446,617);p.l(347,612)},0x9baabc)
        fill(outline {p in p.m(498,665);p.l(601,612);p.l(576,658)},0xffce00)
    }
    ctx.restoreGState()
}
var results: [Int: Data] = [:]
for points in [16,32,128,256,512] {
    for scale in 1...2 {
        let n = points*scale
        if results[n] == nil {
            let resolution = CGFloat(n)/1024
            let ctx = CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:0,space:rgb,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.translateBy(x:0,y:CGFloat(n))
            ctx.scaleBy(x:resolution,y:-resolution)
            paint(ctx,n)
            let bitmap = NSBitmapImageRep(cgImage:ctx.makeImage()!)
            results[n] = bitmap.representation(using:.png,properties:[:])!
        }
        let suffix = scale == 1 ? "" : "@2x"
        try results[n]!.write(to:icons.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
    }
}
try results[1024]!.write(to:root.appendingPathComponent("Ride.png"))

import AppKit
import KinbarCore

/// Renders every pose and frame of a pet into one PNG (rows: poses, columns: frames).
public enum SpriteSheet {
    public static let poses: [Pose] = [.working, .waiting, .done, .sleeping, .error, .empty]

    public static func png(for sprite: PetSprite, height: CGFloat, background: NSColor = NSColor(white: 0.13, alpha: 1)) -> Data {
        let cellW = (height * CGFloat(sprite.aspect)).rounded(), cellH = height, gap: CGFloat = 4
        let columns = poses.map(PetRenderer.frameCount).max() ?? 1
        let width = Int(CGFloat(columns) * (cellW + gap) + gap)
        let total = Int(CGFloat(poses.count) * (cellH + gap) + gap)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: total, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.saveGraphicsState()
        // Flip so (0, 0) is top-left, as the renderer expects.
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx.cgContext, flipped: true)
        ctx.cgContext.translateBy(x: 0, y: CGFloat(total))
        ctx.cgContext.scaleBy(x: 1, y: -1)
        background.setFill()
        NSRect(x: 0, y: 0, width: width, height: total).fill()
        for (row, pose) in poses.enumerated() {
            for frame in 0..<PetRenderer.frameCount(pose) {
                let cell = NSRect(x: gap + CGFloat(frame) * (cellW + gap), y: gap + CGFloat(row) * (cellH + gap),
                                  width: cellW, height: cellH)
                NSColor(white: 0.2, alpha: 1).setFill()
                cell.fill()
                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(rect: cell).addClip()
                PetRenderer.draw(sprite, pose: pose, frame: frame, in: cell)
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:]) ?? Data()
    }
}

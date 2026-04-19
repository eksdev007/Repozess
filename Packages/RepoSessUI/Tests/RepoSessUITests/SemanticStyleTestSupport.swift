import CoreGraphics
import Testing

func expectEqual(_ lhs: CGFloat, _ rhs: CGFloat, tolerance: CGFloat = 0.0001) {
    #expect(abs(lhs - rhs) <= tolerance)
}

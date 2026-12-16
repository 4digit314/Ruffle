import 'dart:math' as math;

/// Retained animation directions. Option 03 is deliberately static-only.
enum HostSkin { inkWash, penInk, pencilWash }

enum HostView { front, threeQuarter, profile, back }

enum HostExpression { neutral, smile, speaking }

enum HostAction {
  idle,
  walk,
  wave,
  handshake,
  gift,
  enterDoor,
  exitDoor,
  enterVehicle,
  exitVehicle,
}

/// Angles are radians, limbs point down at rest. No retained frame history.
final class HostPose {
  const HostPose({
    this.leftShoulder = .12,
    this.leftElbow = -.12,
    this.rightShoulder = -.12,
    this.rightElbow = .12,
    this.leftHip = 0,
    this.leftKnee = 0,
    this.rightHip = 0,
    this.rightKnee = 0,
    this.bob = 0,
    this.lean = 0,
    this.x = 0,
    this.opacity = 1,
    this.view = HostView.threeQuarter,
    this.expression = HostExpression.neutral,
    this.holdingGift = false,
  });
  final double leftShoulder, leftElbow, rightShoulder, rightElbow;
  final double leftHip, leftKnee, rightHip, rightKnee, bob, lean, x, opacity;
  final HostView view;
  final HostExpression expression;
  final bool holdingGift;

  static HostPose at(HostAction action, double phase, {HostView? view}) {
    final p = phase.clamp(0.0, 1.0);
    final wave = math.sin(p * math.pi * 2);
    final stride = math.sin(p * math.pi * 4);
    final envelope = math.sin(p * math.pi);
    final smooth = p * p * (3 - 2 * p);
    final walking =
        action == HostAction.walk ||
        action == HostAction.enterDoor ||
        action == HostAction.exitDoor ||
        action == HostAction.enterVehicle ||
        action == HostAction.exitVehicle;
    final entering =
        action == HostAction.enterDoor || action == HostAction.enterVehicle;
    final exiting =
        action == HostAction.exitDoor || action == HostAction.exitVehicle;
    return HostPose(
      expression:
          action == HostAction.wave ||
              action == HostAction.gift ||
              action == HostAction.handshake
          ? HostExpression.smile
          : HostExpression.neutral,
      view:
          view ??
          (entering
              ? HostView.back
              : walking
              ? HostView.profile
              : HostView.threeQuarter),
      leftShoulder: walking
          ? -.35 * stride
          : action == HostAction.gift
          ? -.55 * envelope
          : .12,
      leftElbow: action == HostAction.gift ? -1.05 * envelope : -.12,
      rightShoulder: walking
          ? .35 * stride
          : action == HostAction.wave
          ? -.12 - 2.23 * envelope
          : action == HostAction.handshake
          ? -.85 * envelope
          : action == HostAction.gift
          ? -.55 * envelope
          : -.12,
      rightElbow: action == HostAction.wave
          ? .12 + (-.72 - .35 * math.sin(p * math.pi * 8)) * envelope
          : action == HostAction.handshake
          ? -.8 * envelope
          : action == HostAction.gift
          ? -1.05 * envelope
          : .12,
      leftHip: walking ? .38 * stride : 0,
      rightHip: walking ? -.38 * stride : 0,
      leftKnee: walking ? math.max(0, -stride) * .55 : 0,
      rightKnee: walking ? math.max(0, stride) * .55 : 0,
      bob: walking ? -2 * stride.abs() : -.8 * wave,
      lean: action == HostAction.handshake ? -.04 * envelope : 0,
      x: entering
          ? 38 * smooth
          : exiting
          ? -38 * (1 - smooth)
          : 0,
      opacity: entering
          ? 1 - smooth
          : exiting
          ? smooth
          : 1,
      holdingGift: action == HostAction.gift,
    );
  }
}

/// Fixed story slots repeat exactly, independently of raffle randomness.
({HostAction action, double phase}) winterHostMoment(
  double seconds,
  int variation,
) {
  final t = seconds % 60;
  if (t >= 12 && t < 18) return (action: HostAction.wave, phase: (t - 12) / 6);
  if (t >= 36 && t < 44) {
    return (
      action: variation.isEven ? HostAction.gift : HostAction.wave,
      phase: (t - 36) / 8,
    );
  }
  return (action: HostAction.idle, phase: (t % 4) / 4);
}

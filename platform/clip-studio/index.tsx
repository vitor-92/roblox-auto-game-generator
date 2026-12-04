import { Composition, registerRoot } from "remotion";
import { ProClip } from "./ProClip";
import { FPS, HEIGHT, WIDTH, type ProClipPlan } from "./plan";

const preview: ProClipPlan = {
  src: "https://remotion.media/video.mp4",
  duration: 12,
  hook: "1% de chance: minha abóbora virou NEBULOSA",
  payoff: "vale x30!",
  impact: 6,
  coldOpen: 0.7,
  slow: { from: 5.6, to: 8 },
  beats: [{ at: 4.5, label: "strike" }],
  template: "surprise",
  sound: true,
};

function Root() {
  return <Composition
    id="ProClip"
    component={ProClip as unknown as React.ComponentType<Record<string, unknown>>}
    fps={FPS}
    width={WIDTH}
    height={HEIGHT}
    durationInFrames={Math.round(preview.duration * FPS)}
    defaultProps={preview as unknown as Record<string, unknown>}
    calculateMetadata={({ props }) => ({ durationInFrames: Math.max(1, Math.round(Number(props.duration) * FPS)) })}
  />;
}

registerRoot(Root);

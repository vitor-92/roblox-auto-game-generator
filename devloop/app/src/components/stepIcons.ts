import { BarChart3, FlaskConical, Hammer, Lightbulb, Rocket, TrendingUp, UploadCloud, type LucideIcon } from "lucide-react";
import type { JourneyStep } from "../routes";

export const STEP_ICON: Record<JourneyStep, LucideIcon> = { idea: Lightbulb, build: Hammer, test: FlaskConical, publish: UploadCloud, launch: Rocket, metrics: BarChart3, grow: TrendingUp };

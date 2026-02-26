import type {DeliveryChannel} from "./types";

export function selectDeliveryChannel(attemptNumber: number): DeliveryChannel {
  if (attemptNumber <= 2) {
    return "primary";
  }
  return "backup";
}

export function classifyAttemptType(attemptNumber: number): "retry" | "failover" {
  return attemptNumber <= 2 ? "retry" : "failover";
}

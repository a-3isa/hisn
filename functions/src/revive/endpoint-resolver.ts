import {HttpError} from "./errors";
import type {ReviveRepository} from "./repositories";
import type {RecipientEndpoint} from "./types";

export async function resolveLatestActiveEndpoint(
  repository: ReviveRepository,
  recipientId: string,
): Promise<RecipientEndpoint> {
  const endpoint = await repository.getLatestActiveEndpoint(recipientId);
  if (!endpoint) {
    throw new HttpError(
      404,
      "endpoint_not_found",
      "No active recipient endpoint found",
      {recipientId},
    );
  }
  return endpoint;
}

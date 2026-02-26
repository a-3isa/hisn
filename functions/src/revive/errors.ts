import type {Response} from "firebase-functions/v1";
import type {ApiErrorBody} from "./types";

export class HttpError extends Error {
  status: number;
  code: string;
  details?: unknown;

  constructor(status: number, code: string, message: string, details?: unknown) {
    super(message);
    this.name = "HttpError";
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

export function isHttpError(error: unknown): error is HttpError {
  return error instanceof HttpError;
}

export function sendApiError(response: Response, error: HttpError): void {
  const body: ApiErrorBody = {
    error: error.code,
    message: error.message,
    details: error.details,
  };
  response.status(error.status).json(body);
}

export function toHttpError(error: unknown): HttpError {
  if (isHttpError(error)) {
    return error;
  }
  if (error instanceof Error) {
    return new HttpError(500, "internal_error", error.message);
  }
  return new HttpError(500, "internal_error", "Unexpected internal error");
}

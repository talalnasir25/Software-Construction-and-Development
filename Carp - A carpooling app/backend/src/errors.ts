// Every error leaves the backend in the same shape:
//   { "error": { "code": "PAST_TIME", "message": "This time has already passed." } }
// The app shows the message. The AI agent reads the code.

import type { ErrorRequestHandler, RequestHandler } from 'express';
import { z } from 'zod';

/** A problem the user should hear about. */
export class AppError extends Error {
  status: number;
  code: string;
  details: object;

  constructor(status: number, code: string, message: string, details: object = {}) {
    super(message);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

/** The database is stopped, restarting or can't be reached. A connection that is lost in the middle has no code. */
const isDatabaseGone = (code = '', message = '') =>
  ['ECONNREFUSED', 'ECONNRESET', '57P01', '57P02', '57P03'].includes(code) || /^(Connection terminated|timeout exceeded when trying to connect)/.test(message);

/** Turns any error into an AppError. Unknown errors are logged and hidden from the user. */
function toAppError(error: unknown): AppError {
  if (error instanceof AppError) return error;
  if (error instanceof z.ZodError) {
    return new AppError(400, 'INVALID_INPUT', error.issues[0]?.message ?? 'Something in this request is not valid.');
  }
  const { type, code, message, status = 0 } = error as { type?: string; code?: string; message?: string; status?: number };
  if (type === 'entity.parse.failed') return new AppError(400, 'INVALID_INPUT', 'This request is not valid JSON.');
  if (type === 'entity.too.large') return new AppError(413, 'TOO_LARGE', 'This request is too large.');
  if (status >= 400 && status < 500) return new AppError(status, 'INVALID_INPUT', 'This request is not valid.'); // from Express, for example a broken address
  if (code === '22021' || code === '22P05') return new AppError(400, 'INVALID_INPUT', 'This text has a sign that cannot be saved.'); // the zero character

  console.error(new Date().toISOString(), error);
  if (isDatabaseGone(code, message)) return new AppError(503, 'DATABASE_DOWN', 'The database is not running.');
  return new AppError(500, 'SERVER_ERROR', 'Something went wrong on the server.');
}

export const notFound: RequestHandler = () => {
  throw new AppError(404, 'NOT_FOUND', 'This address does not exist.');
};

export const errorHandler: ErrorRequestHandler = (error, _req, res, next) => {
  if (res.headersSent) return next(error);
  const { status, code, message, details } = toAppError(error);
  res.status(status).json({ error: { code, message, ...details } });
};

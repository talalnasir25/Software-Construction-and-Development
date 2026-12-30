// Decides who may use an address: nobody without a login, and only the right role.

import type { Request, RequestHandler, Response } from 'express';
import { AppError } from '../errors.ts';
import type { Role, User } from '../users/users.ts';
import { findUserByToken } from './sessions.ts';

/** Any logged-in user, or only the given roles: requireLogin(), requireLogin('driver'). */
export function requireLogin(...roles: Role[]): RequestHandler {
  return async (req, res, next) => {
    const token = tokenOf(req);
    const user = token ? await findUserByToken(token) : null;
    if (!user) throw new AppError(401, 'NOT_LOGGED_IN', 'Please log in again.');
    if (roles.length && !roles.includes(user.role)) {
      throw new AppError(403, 'NOT_ALLOWED', 'Your account is not allowed to do this.');
    }
    res.locals.user = user;
    next();
  };
}

/** The logged-in user. Only works behind requireLogin. */
export const currentUser = (res: Response): User => res.locals.user as User;

export function tokenOf(req: Request): string | null {
  return /^Bearer (\S+)$/.exec(req.headers.authorization ?? '')?.[1] ?? null;
}

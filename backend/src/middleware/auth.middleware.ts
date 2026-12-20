import { NextFunction, Request, Response } from 'express';
import rateLimit from 'express-rate-limit';
import type { StaffFacilityResolver } from '../repositories/staffFacility.repository';
import { AccessTokenPayload, UserRole, verifyAccessToken } from '../utils/crypto';

export interface AuthenticatedRequest extends Request {
  user?: AccessTokenPayload;
  staffFacilityId?: string;
}

export function requireAuth(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction
): void {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    res.status(401).json({ error: 'Missing or invalid Authorization header' });
    return;
  }

  const token = authHeader.slice(7).trim();
  try {
    req.user = verifyAccessToken(token);
    next();
  } catch {
    res.status(401).json({ error: 'Invalid or expired access token' });
  }
}

export function requireRole(...allowedRoles: UserRole[]) {
  return (
    req: AuthenticatedRequest,
    res: Response,
    next: NextFunction
  ): void => {
    if (!req.user) {
      res.status(401).json({ error: 'Authentication required' });
      return;
    }
    if (!allowedRoles.includes(req.user.role)) {
      res.status(403).json({
        error: 'Forbidden: insufficient role permissions',
        requiredRoles: allowedRoles,
      });
      return;
    }
    next();
  };
}

export function requireStaffFacility(resolveStaffFacility: StaffFacilityResolver) {
  return async (
    req: AuthenticatedRequest,
    res: Response,
    next: NextFunction
  ): Promise<void> => {
    if (!req.user) {
      res.status(401).json({ error: 'Authentication required' });
      return;
    }
    try {
      const facilityId = await resolveStaffFacility(req.user.sub);
      if (!facilityId) {
        res.status(403).json({
          error: 'No active facility assignment found for this account',
          code: 'NO_FACILITY_ASSIGNMENT',
        });
        return;
      }
      req.staffFacilityId = facilityId;
      next();
    } catch (err) {
      next(err);
    }
  };
}

export function createAuthRateLimiter(maxAttempts = 5, windowMs = 15 * 60_000) {
  return rateLimit({
    windowMs,
    max: maxAttempts,
    standardHeaders: true,
    legacyHeaders: false,
    message: {
      error: 'Too many authentication attempts. Please try again later.',
    },
  });
}

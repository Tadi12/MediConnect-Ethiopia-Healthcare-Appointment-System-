import * as Sentry from '@sentry/node';

/**
 * Thin wrapper around the Sentry SDK (FR-050).
 *
 * When no DSN is configured the wrapper stays disabled and every call is a
 * no-op, so local development, CI, and tests behave exactly as before.
 * `captureException` can be injected (tests, alternate transports); when
 * provided it replaces the real SDK capture and `Sentry.init` is skipped.
 */

export type SentryCaptureContext = Record<string, unknown>;

interface SentryState {
  enabled: boolean;
  capture: (error: unknown, context?: SentryCaptureContext) => void;
}

const disabledState: SentryState = {
  enabled: false,
  capture: () => undefined,
};

let state: SentryState = disabledState;

export function isSentryEnabled(): boolean {
  return state.enabled;
}

export function initSentry(
  options: {
    dsn?: string;
    environment?: string;
    tracesSampleRate?: number;
    captureException?: (
      error: unknown,
      context?: SentryCaptureContext
    ) => void;
  } = {}
): boolean {
  const dsn = options.dsn?.trim();
  if (!dsn && !options.captureException) {
    state = disabledState;
    return false;
  }

  if (!options.captureException) {
    Sentry.init({
      dsn,
      environment:
        options.environment || process.env.NODE_ENV || 'development',
      tracesSampleRate: options.tracesSampleRate ?? 0,
    });
  }

  state = {
    enabled: true,
    capture:
      options.captureException ??
      ((error, context) => {
        Sentry.captureException(
          error,
          context ? { extra: context } : undefined
        );
      }),
  };
  return true;
}

/** Reports an unexpected error. Never throws. */
export function reportError(
  error: unknown,
  context?: SentryCaptureContext
): void {
  try {
    state.capture(error, context);
  } catch {
    // Error reporting must never crash the request/job it was called from.
  }
}

/** Returns the wrapper to its disabled state (used by tests). */
export function resetSentry(): void {
  state = disabledState;
}

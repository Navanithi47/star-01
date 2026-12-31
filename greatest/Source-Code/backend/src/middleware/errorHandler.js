export function notFoundHandler(req, res) {
  res.status(404).json({
    error: {
      code: 'NOT_FOUND',
      message: `Route ${req.method} ${req.path} not found.`,
    },
  });
}

export function createErrorHandler(isProduction) {
  // eslint-disable-next-line no-unused-vars
  return function errorHandler(err, req, res, next) {
    if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
      return res.status(400).json({
        error: {
          code: 'INVALID_JSON',
          message: 'Malformed JSON request body.',
        },
      });
    }

    const status = err.statusCode || err.status || 500;
    const message =
      isProduction && status >= 500
        ? 'An internal server error occurred.'
        : err.message || 'An internal server error occurred.';

    return res.status(status).json({
      error: {
        code: status >= 500 ? 'INTERNAL_ERROR' : 'REQUEST_ERROR',
        message,
      },
    });
  };
}

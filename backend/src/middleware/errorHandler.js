// eslint-disable-next-line no-unused-vars
export function errorHandler(err, req, res, next) {
  if (!err.status || err.status >= 500) console.error(err);
  res.status(err.status || 500).json({
    error: err.status ? err.message : 'Server error',
  });
}
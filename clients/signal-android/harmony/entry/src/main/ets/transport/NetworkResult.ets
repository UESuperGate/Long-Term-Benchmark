export class NonSuccessfulResponseCodeException extends Error {
  readonly code: number;

  constructor(code: number, message?: string) {
    super(message ?? `HTTP ${code}`);
    this.code = code;
  }
}

export type NetworkFetcher<T> = () => Promise<T>;

export class NetworkResult<T> {
  static async fromFetch<U>(fetcher: NetworkFetcher<U>): Promise<NetworkResult<U>> {
    try {
      const result = await fetcher();
      return new Success(result);
    } catch (error) {
      if (error instanceof NonSuccessfulResponseCodeException) {
        return new StatusCodeError(error);
      }
      if (error instanceof Error) {
        if (error.name === 'NetworkError' || error.message.includes('network')) {
          return new NetworkError(error);
        }
        return new ApplicationError(error);
      }
      return new ApplicationError(new Error(`${error}`));
    }
  }

  isSuccess(): boolean {
    return this instanceof Success;
  }

  getOrThrow(): T {
    if (this instanceof Success) {
      return this.result;
    }
    if (this instanceof StatusCodeError) {
      throw this.exception;
    }
    if (this instanceof NetworkError || this instanceof ApplicationError) {
      throw this.cause;
    }
    throw new Error('NetworkResult: no value');
  }

  getFailureOrThrow(): Error {
    if (this instanceof Success) {
      throw new Error('NetworkResult: success');
    }
    if (this instanceof StatusCodeError) {
      return this.exception;
    }
    if (this instanceof NetworkError || this instanceof ApplicationError) {
      return this.cause;
    }
    return new Error('NetworkResult: unknown failure');
  }
}

export class StatusCodeError<T> extends NetworkResult<T> {
  readonly exception: NonSuccessfulResponseCodeException;

  constructor(exception: NonSuccessfulResponseCodeException) {
    super();
    this.exception = exception;
  }

  get code(): number {
    return this.exception.code;
  }
}

export class NetworkError<T> extends NetworkResult<T> {
  readonly cause: Error;

  constructor(cause: Error) {
    super();
    this.cause = cause;
  }
}

export class ApplicationError<T> extends NetworkResult<T> {
  readonly cause: Error;

  constructor(cause: Error) {
    super();
    this.cause = cause;
  }
}

export class Success<T> extends NetworkResult<T> {
  readonly result: T;

  constructor(result: T) {
    super();
    this.result = result;
  }
}

export function is2xx(statusCode: number): boolean {
  return statusCode >= 200 && statusCode < 300;
}

export function websocketStatusToResult<T>(statusCode: number, body: T): NetworkResult<T> {
  if (is2xx(statusCode)) {
    return new Success(body);
  }
  return new StatusCodeError(new NonSuccessfulResponseCodeException(statusCode));
}
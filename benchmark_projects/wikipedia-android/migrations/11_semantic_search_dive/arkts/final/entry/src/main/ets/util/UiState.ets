export class UiState<T> {
  static readonly KIND_LOADING: string = 'loading';
  static readonly KIND_SUCCESS: string = 'success';
  static readonly KIND_ERROR: string = 'error';

  readonly kind: string;
  readonly data: T | null;
  readonly error: Error | null;

  private constructor(kind: string, data: T | null, error: Error | null) {
    this.kind = kind;
    this.data = data;
    this.error = error;
  }

  static loading<T>(): UiState<T> {
    return new UiState<T>(UiState.KIND_LOADING, null, null);
  }

  static success<T>(data: T): UiState<T> {
    return new UiState<T>(UiState.KIND_SUCCESS, data, null);
  }

  static error<T>(err: Error): UiState<T> {
    return new UiState<T>(UiState.KIND_ERROR, null, err);
  }
}

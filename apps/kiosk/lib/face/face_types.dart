/// The on-device face model's contract. Swapping the model file means changing only this.
abstract final class FaceModelSpec {
  static const version = 'mobilefacenet-192-v1';
  static const inputSize = 112;
  static const dims = 192;
  static const mean = 127.5;
  static const std = 128.0;
}

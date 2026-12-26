import 'package:fast_llama/fast_llama.dart';

import 'local_models.dart';

typedef ModelFile = ({
  String name,
  int bytes,
  String sha256,
  Map<ModelSource, String> sources,
});

class CatalogModel {
  CatalogModel(this.role, List<ModelFile> weights, {this.draft, this.template})
    : files = List.unmodifiable([...weights, ?draft]);

  final ModelRole role;
  final List<ModelFile> files;
  final ModelFile? draft;
  final QwenTemplate? template;

  int get bytes => files.fold(0, (sum, file) => sum + file.bytes);
}

ModelFile _gguf(
  String repo,
  String name,
  int bytes,
  String sha256, {
  required String modelScope,
  required String huggingFace,
}) => (
  name: name.split('/').last,
  bytes: bytes,
  sha256: sha256,
  sources: {
    .modelScope:
        'https://www.modelscope.cn/models/$repo/resolve/$modelScope/$name',
    .huggingFace: 'https://huggingface.co/$repo/resolve/$huggingFace/$name',
  },
);

final modelCatalog = [
  // The embedder comes first, then the reranker.
  CatalogModel(.retrieval, [
    _gguf(
      'Qwen/Qwen3-Embedding-0.6B-GGUF',
      'Qwen3-Embedding-0.6B-Q8_0.gguf',
      639150592,
      '06507c7b42688469c4e7298b0a1e16deff06caf291cf0a5b278c308249c3e439',
      modelScope: 'a6804f0dece24ece939f52ffa3316fd650ca1839',
      huggingFace: '370f27d7550e0def9b39c1f16d3fbaa13aa67728',
    ),
    _gguf(
      'ggml-org/Qwen3-Reranker-0.6B-Q8_0-GGUF',
      'qwen3-reranker-0.6b-q8_0.gguf',
      639153184,
      '22c9979ce4fbcdc5acdc310c6641c32797eff1aa980b8f7a2db8a8ea23429a48',
      modelScope: 'd36d5f9ff958d4f5c125c4454bcd049ebb17f424',
      huggingFace: 'a02f48bb4f057028298c21fa033da2b30d7742d5',
    ),
  ]),
  CatalogModel(.chat4, [
    _gguf(
      'unsloth/Qwen3.5-4B-GGUF',
      'Qwen3.5-4B-Q4_K_M.gguf',
      2740937888,
      '00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4',
      modelScope: '167b4afc359863325cb4164418c715421b4e9118',
      huggingFace: 'e87f176479d0855a907a41277aca2f8ee7a09523',
    ),
  ], template: .qwen35),
  CatalogModel(.chat9, [
    _gguf(
      'unsloth/Qwen3.5-9B-GGUF',
      'Qwen3.5-9B-Q4_K_M.gguf',
      5680522464,
      '03b74727a860a56338e042c4420bb3f04b2fec5734175f4cb9fa853daf52b7e8',
      modelScope: 'ae90f0d1c1be2b9250b0ef68265615f6fe3c777b',
      huggingFace: '3885219b6810b007914f3a7950a8d1b469d598a5',
    ),
  ], template: .qwen35),
  CatalogModel(.chat9q6, [
    _gguf(
      'unsloth/Qwen3.5-9B-GGUF',
      'Qwen3.5-9B-Q6_K.gguf',
      7458301152,
      '91898433cf5ce0a8f45516a4cc3e9343b6e01d052d01f684309098c66a326c59',
      modelScope: 'ae90f0d1c1be2b9250b0ef68265615f6fe3c777b',
      huggingFace: '3885219b6810b007914f3a7950a8d1b469d598a5',
    ),
  ], template: .qwen35),
  CatalogModel(
    .chat27,
    [
      _gguf(
        'unsloth/Qwen3.8-27B-GGUF',
        'Qwen3.8-27B-UD-Q4_K_M.gguf',
        16564259744,
        '1bce504dfecd84153666928a41d8a66706f0158d3a317bc5196b72819d7dc529',
        modelScope: '19ddb505efe60a7dde1a4faf67354f7acd98b093',
        huggingFace: '4af51b3542f775b0a8e4b310bfb3f17e01c306c9',
      ),
    ],
    draft: _gguf(
      'z-lab/Qwen3.8-27B-DFlash2-GGUF',
      'Qwen3.8-27B-DFlash2-Q4_K_M.gguf',
      1143006816,
      '1a25c56858e1ebe93f2718ac1d49d1151f9323325c1bbfd6209370f4db131ebd',
      modelScope: '3a81fd8ff9232e5c562fc2fa34a584a6f1056b46',
      huggingFace: '2d9571f8ce46e151f61c6499c99dee6079e1d610',
    ),
    template: .qwen38,
  ),
  CatalogModel(.chat35q4, [
    _gguf(
      'unsloth/Qwen4-35B-A3B-GGUF',
      'UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf',
      24719106144,
      'df7f699db92f4950ec820c89925eb40d912ea6a4c3f0388610b37ffe8a9421e6',
      modelScope: '665334bb323f5d8132b7589111c5e794695a14a1',
      huggingFace: '3260a77d6f04ad2a5b227b1915b6a1d148140fad',
    ),
    _gguf(
      'unsloth/Qwen4-35B-A3B-GGUF',
      'UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf',
      11520258240,
      '419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4',
      modelScope: '0cf55b45d14d0748b18b60b317acef3f8acf6091',
      huggingFace: '3260a77d6f04ad2a5b227b1915b6a1d148140fad',
    ),
  ], template: .qwen4),
  CatalogModel(.chat35, [
    _gguf(
      'unsloth/Qwen4-35B-A3B-GGUF',
      'UD-Q5_K_XL/Qwen4-35B-A3B-UD-Q5_K_XL-00001-of-00002.gguf',
      27838636640,
      '22db74d363c3e30d1c5d6aee2a73cecbf845cb4d072119bafe2b942cd26639a3',
      modelScope: '07ce1d148ab5aec2320e5eaebf645ce920b1697c',
      huggingFace: '3260a77d6f04ad2a5b227b1915b6a1d148140fad',
    ),
    _gguf(
      'unsloth/Qwen4-35B-A3B-GGUF',
      'UD-Q5_K_XL/Qwen4-35B-A3B-UD-Q5_K_XL-00002-of-00002.gguf',
      15360344256,
      '936673997e4764f046df6db5b59875c26b2b7cd0dfeb4e369458b02bb9c2f25e',
      modelScope: '0cf55b45d14d0748b18b60b317acef3f8acf6091',
      huggingFace: '3260a77d6f04ad2a5b227b1915b6a1d148140fad',
    ),
  ], template: .qwen4),
  CatalogModel(.chat35q6, [
    _gguf(
      'unsloth/Qwen4-35B-A3B-GGUF',
      'UD-Q6_K_XL/Qwen4-35B-A3B-UD-Q6_K_XL-00001-of-00002.gguf',
      30450999392,
      '106ea147064cf7844dd3c078c294542cdf71280bb71cd9fed33a3cfebbf41f33',
      modelScope: '983f6a16032a76181bc8897272d1eed118805564',
      huggingFace: '3260a77d6f04ad2a5b227b1915b6a1d148140fad',
    ),
    _gguf(
      'unsloth/Qwen4-35B-A3B-GGUF',
      'UD-Q6_K_XL/Qwen4-35B-A3B-UD-Q6_K_XL-00002-of-00002.gguf',
      21760487616,
      '537fac733dd303202d4d13e517fd27eb0726b4e6452a45ae6540fa5db067ba0e',
      modelScope: '0cf55b45d14d0748b18b60b317acef3f8acf6091',
      huggingFace: '3260a77d6f04ad2a5b227b1915b6a1d148140fad',
    ),
  ], template: .qwen4),
];

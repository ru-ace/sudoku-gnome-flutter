import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_gnome_flutter/core/fastrand.dart';

void main() {
  group('fastrand 2.5.0', () {
    test('эталонные значения WyRand для seed 0 и 12345', () {
      final rng0 = FastrandRng.withSeed(0);
      expect(List<int>.generate(4, (_) => rng0.genU64()), [
        0x9a45cd888d59f0d6,
        91298403691422709,
        1747996488805885078,
        5609826828018144761,
      ]);

      final rng32 = FastrandRng.withSeed(0);
      expect(List<int>.generate(4, (_) => rng32.genU32()), [
        2371481814,
        412509173,
        2548540566,
        662328825,
      ]);

      final rng = FastrandRng.withSeed(12345);
      expect(List<int>.generate(3, (_) => rng.genU64()), [
        0xb699757c9eced02d,
        0xfb4802058acc1d22,
        0xcb97a000ea275afb,
      ]);
    });

    test('эталонные значения gen_mod (Lemire)', () {
      expect(FastrandRng.withSeed(0).genModU64(4), 2);
      expect(FastrandRng.withSeed(0).genModU64(9), 5);
      expect(FastrandRng.withSeed(0).genModU64(81), 48);
      expect(FastrandRng.withSeed(0).genModU32(4), 2);
      expect(FastrandRng.withSeed(0).genModU32(9), 4);
      expect(FastrandRng.withSeed(0).genModU32(81), 44);
    });

    test('один seed — идентичные последовательности u64/u32/usize', () {
      List<int> sequence(FastrandRng rng) => [
        for (var i = 0; i < 30; i++) ...[
          rng.genU64(),
          rng.genU32(),
          rng.usize(81),
          rng.usizeInclusive(8),
          rng.u8Range(0, 3),
        ],
      ];
      expect(
        sequence(FastrandRng.withSeed(42)),
        sequence(FastrandRng.withSeed(42)),
      );
      expect(
        sequence(FastrandRng.withSeed(42)),
        isNot(sequence(FastrandRng.withSeed(43))),
      );
    });

    test('shuffle: перестановка и повторяемость', () {
      List<int> shuffled(int seed) {
        final list = List<int>.generate(81, (i) => i);
        FastrandRng.withSeed(seed).shuffle(list);
        return list;
      }

      final a = shuffled(7);
      expect(a, shuffled(7));
      expect(a.toSet().length, 81);
      expect(a, isNot(shuffled(8)));
      // Эталон для 0..8 из fastrand 2.5.0: [5, 4, 6, 8, 1, 7, 0, 3, 2].
      final small = List<int>.generate(9, (i) => i);
      FastrandRng.withSeed(0).shuffle(small);
      expect(small, [5, 4, 6, 8, 1, 7, 0, 3, 2]);
    });

    test('fork и reseed детерминированы', () {
      final base = FastrandRng.withSeed(0);
      final forked = base.fork();
      expect(forked.seed, 0x9a45cd888d59f0d6);
      expect(
        forked.genU64(),
        FastrandRng.withSeed(0x9a45cd888d59f0d6).genU64(),
      );

      final rng = FastrandRng.withSeed(99);
      rng.genU64();
      rng.reseed(99);
      expect(rng.genU64(), FastrandRng.withSeed(99).genU64());
    });

    test('usize/u8Range respect boundaries', () {
      final rng = FastrandRng.withSeed(1);
      for (var i = 0; i < 100; i++) {
        expect(
          rng.usize(4),
          allOf(greaterThanOrEqualTo(0), lessThanOrEqualTo(3)),
        );
        expect(
          rng.usizeInclusive(8),
          allOf(greaterThanOrEqualTo(0), lessThanOrEqualTo(8)),
        );
        expect(
          rng.u8Range(0, 3),
          allOf(greaterThanOrEqualTo(0), lessThanOrEqualTo(3)),
        );
      }
      expect(() => FastrandRng.withSeed(0).usize(0), throwsArgumentError);
    });
  });
}

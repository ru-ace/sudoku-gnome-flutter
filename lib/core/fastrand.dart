// Дословный порт fastrand 2.5.0 (WyRand + Lemire-редукция), зафиксированного
// в origin/Cargo.lock. Используется генератором QQwing как источник
// детерминированных перестановок.
//
// DECISION: upstream `Rng::new()` берёт энтропию из Instant + thread id, поэтому
// битовое совпадение с ним на разных платформах невозможно. Детерминизм в порте
// определяется для явного seed: `FastrandRng.withSeed(seed)`.
//
// DECISION: нативный Dart int — 64-битный со wrapping-арифметикой (`1 << 64`
// даёт 0), поэтому 128-битные произведения u64*u64 и сдвиги на 64 считаются
// через BigInt; наружу возвращаются u64, представленные знаковым int
// (маска `& mask64` после каждой операции).
//
// Публичный API: FastrandRng.withSeed, genU64, genU32, genModU64, genModU32,
//   usize, usizeInclusive, u8Range, fork, shuffle, reseed, seed.

/// Маска для приведения значения к u64.
const int mask64 = 0xffffffffffffffff;

/// Маска для приведения значения к u32.
const int mask32 = 0xffffffff;

final BigInt _u64Modulus = BigInt.one << 64;
final BigInt _u64Mask = _u64Modulus - BigInt.one;
final BigInt _signBit = BigInt.one << 63;

/// Приводит [value] к беззнаковому u64 (эмуляция wrapping-арифметики Rust).
int toU64(int value) => value & mask64;

/// Приводит [value] к беззнаковому u32.
int toU32(int value) => value & mask32;

BigInt _unsigned64(int value) => BigInt.from(value) & _u64Mask;

/// Возвращает младшие 64 бита [value] как sign-encoded int.
int _fromUnsigned64(BigInt value) {
  final unsigned = value & _u64Mask;
  return unsigned >= _signBit
      ? (unsigned - _u64Modulus).toInt()
      : unsigned.toInt();
}

/// Порт `fastrand::Rng` (2.5.0).
class FastrandRng {
  /// Текущее состояние RNG — ровно одно u64 (`Rng(u64)` в upstream).
  int _state;

  FastrandRng.withSeed(int seed) : _state = toU64(seed);

  /// Апстрим `Rng::get_seed()`.
  int get seed => _state;

  /// Апстрим `Rng::seed(seed)` (сброс состояния).
  void reseed(int seed) => _state = toU64(seed);

  /// Апстрим `Rng::fork()` — новый RNG с seed = следующему gen_u64().
  FastrandRng fork() => FastrandRng.withSeed(genU64());

  /// Порт `Rng::gen_u64()` (WyRand, константы из fastrand 2.5.0).
  int genU64() {
    const int const0 = 0x2d358dccaa6c78a5;
    const int const1 = 0x8bb84b93962eacc9;
    final s = toU64(_state + const0);
    _state = s;
    final product = _unsigned64(s) * _unsigned64(s ^ const1);
    final lo = _fromUnsigned64(product);
    final hi = _fromUnsigned64(product >> 64);
    return toU64(lo ^ hi);
  }

  /// Порт `Rng::gen_u32()` — младшие 32 бита gen_u64().
  int genU32() => genU64() & mask32;

  /// Порт `Rng::gen_mod_u64(n)`: `0..n` без смещения (Lemire + redraw).
  int genModU64(int n) {
    if (n <= 0) {
      throw ArgumentError.value(n, 'n', 'range must not be empty');
    }
    final divisor = _unsigned64(n);
    // Апстрим: r = gen_u64(); hi = (r*n) >> 64; lo = r*n (по модулю 2^64).
    var r = genU64();
    var product = _unsigned64(r) * divisor;
    var hi = product >> 64;
    var lo = product & _u64Mask;
    if (lo < divisor) {
      final threshold =
          (_u64Modulus - divisor) % divisor; // n.wrapping_neg() % n
      while (lo < threshold) {
        r = genU64();
        product = _unsigned64(r) * divisor;
        hi = product >> 64;
        lo = product & _u64Mask;
      }
    }
    return _fromUnsigned64(hi);
  }

  /// Порт `Rng::gen_mod_u32(n)`: `0..n` для 32-битных диапазонов (u8/u32).
  int genModU32(int n) {
    if (n <= 0 || n > mask32) {
      throw ArgumentError.value(n, 'n', 'range must not be empty');
    }
    const int modulus = 1 << 32;
    final divisor = BigInt.from(n);
    var r = genU32();
    var product = BigInt.from(r) * divisor;
    var hi = (product >> 32).toInt();
    var lo = (product & BigInt.from(mask32)).toInt();
    if (lo < n) {
      final threshold = ((BigInt.from(modulus) - divisor) % divisor).toInt();
      while (lo < threshold) {
        r = genU32();
        product = BigInt.from(r) * divisor;
        hi = (product >> 32).toInt();
        lo = (product & BigInt.from(mask32)).toInt();
      }
    }
    return hi;
  }

  /// Порт `Rng::usize(0..n)` на 64-битной платформе (target_pointer_width=64).
  int usize(int endExclusive) => genModU64(endExclusive);

  /// Порт `Rng::usize(..=i)` на 64-битной платформе.
  int usizeInclusive(int endInclusive) => genModU64(endInclusive + 1);

  /// Порт `Rng::u8(low..=high)` для неполного диапазона (ветка
  /// `rng_integer!`: low + gen_mod_u32(len)).
  int u8Range(int low, int high) {
    if (low < 0 || high > 255 || low > high) {
      throw ArgumentError.value((low, high), 'range', 'invalid u8 range');
    }
    return low + genModU32(high - low + 1);
  }

  /// Порт `Rng::shuffle`: for i in 1..len swap(i, usize(..=i)).
  void shuffle<T>(List<T> list) {
    for (var i = 1; i < list.length; i++) {
      final j = usizeInclusive(i);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
  }
}

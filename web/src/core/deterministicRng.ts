/**
 * Exact 64-bit unsigned port of `Companions.rand(_:_:)` in DialKit/Companions.swift
 * so every frame generates identical deterministic particle/vignette coordinates.
 */
const MASK64 = 0xffff_ffff_ffff_ffffn;
const C1 = 2_654_435_761n;
const C2 = 40_503n;
const C3 = 977n;
const C4 = 0x5bd1_e995n;

export function detRand(i: number, channel: number): number {
  const a = BigInt.asUintN(64, BigInt.asIntN(64, BigInt(Math.trunc(i))) * C1);
  const b = BigInt.asUintN(64, BigInt.asIntN(64, BigInt(Math.trunc(channel))) * C2);
  let x = (a + b + C3) & MASK64;
  x ^= x >> 13n;
  x = (x * C4) & MASK64;
  x ^= x >> 15n;
  return Number(x % 10_000n) / 10_000;
}

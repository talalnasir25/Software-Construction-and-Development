// Distance and price of a trip. The prices are in config/business-rules.json.

import { rules, vehicleTypes, type VehicleType } from '../config.ts';

interface Position {
  latitude: number;
  longitude: number;
}

export function straightKm(from: Position, to: Position): number {
  const radians = (degrees: number) => (degrees * Math.PI) / 180;
  const half =
    Math.sin(radians(to.latitude - from.latitude) / 2) ** 2 +
    Math.cos(radians(from.latitude)) *
      Math.cos(radians(to.latitude)) *
      Math.sin(radians(to.longitude - from.longitude) / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(half));
}

/** The straight line, made a bit longer because roads are never straight. */
export const roadKm = (from: Position, to: Position): number =>
  Math.max(0.1, Math.round(straightKm(from, to) * rules.booking.roadFactor * 10) / 10);

/** Whole rupees, always rounded up. */
export function fareFor(type: VehicleType, km: number): number {
  const { baseFare, farePerKm } = rules.vehicles[type];
  const tenthsOfKm = Math.round(km * 10); // whole numbers, so 12.3 km x 50 is exactly 615
  return baseFare + Math.ceil((farePerKm * tenthsOfKm) / 10);
}

export function faresFor(km: number): Record<VehicleType, number> {
  return Object.fromEntries(vehicleTypes.map((type) => [type, fareFor(type, km)])) as Record<VehicleType, number>;
}

export function percentOf(percent: number, amount: number): number {
  return Math.ceil(Math.round(amount * percent * 100) / 10_000);
}

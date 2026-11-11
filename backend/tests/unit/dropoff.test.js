import { parseHours, isOpenNow, distanceKm, cleanAccepts } from '../../src/utils/dropoff.js';

describe('drop-off helpers', () => {
  test('reads opening hours from text', () => {
    expect(parseHours('10:00 - 22:00, every day')).toEqual({ open: 600, close: 1320 });
    expect(parseHours('Mon-Fri 9:30-17:45')).toEqual({ open: 570, close: 1065 });
    expect(parseHours('call us')).toBeNull();
    expect(parseHours('10:00 - 25:00')).toBeNull();
  });

  test('knows whether a place is open', () => {
    const at = (h, m) => new Date(2026, 10, 11, h, m);
    expect(isOpenNow('10:00 - 22:00', at(12, 0))).toBe(true);
    expect(isOpenNow('10:00 - 22:00', at(9, 59))).toBe(false);
    expect(isOpenNow('10:00 - 22:00', at(22, 0))).toBe(false);
    expect(isOpenNow('22:00 - 06:00', at(23, 30))).toBe(true); // past midnight
    expect(isOpenNow('22:00 - 06:00', at(12, 0))).toBe(false);
    expect(isOpenNow('no times', at(12, 0))).toBeNull();
  });

  test('works out the distance between two places', () => {
    expect(distanceKm(3.1579, 101.7116, 3.1579, 101.7116)).toBeCloseTo(0, 5);
    // KLCC to Mid Valley is a few kilometres
    const d = distanceKm(3.1579, 101.7116, 3.118, 101.677);
    expect(d).toBeGreaterThan(4);
    expect(d).toBeLessThan(7);
  });

  test('keeps only known item types', () => {
    expect(cleanAccepts(['Plastic', ' paper ', 'nonsense', 'plastic'])).toEqual(['plastic', 'paper']);
    expect(cleanAccepts('glass, ewaste,xyz')).toEqual(['glass', 'ewaste']);
    expect(cleanAccepts(undefined)).toEqual([]);
  });
});

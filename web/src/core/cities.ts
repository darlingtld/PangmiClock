import type { DialLanguage } from "./calendarNames";
import { distanceMeters } from "./weather";

export interface CityEntry {
  slug: string;
  en: string;
  hans: string;
  hant: string;
  pinyin: string;
  lat: number;
  lon: number;
  tz: string;
}

/**
 * Bundled 120-city static index (spec §8b.3):
 * - Zero-prompt frame-1 onboarding via Intl timezone
 * - Synchronous CJK/English/Pinyin search ahead of Open-Meteo Geocoding
 *   (eliminates verified 2-char CJK misses for 纽约/首尔/台北/东京/伦敦)
 */
const RAW_CITIES: readonly [string, string, string, string, string, number, number, string][] = [
  // Greater China (32)
  ["shanghai", "Shanghai", "上海", "上海", "shanghai", 31.23, 121.47, "Asia/Shanghai"],
  ["beijing", "Beijing", "北京", "北京", "beijing", 39.90, 116.41, "Asia/Shanghai"],
  ["shenzhen", "Shenzhen", "深圳", "深圳", "shenzhen", 22.54, 114.06, "Asia/Shanghai"],
  ["guangzhou", "Guangzhou", "广州", "廣州", "guangzhou", 23.13, 113.26, "Asia/Shanghai"],
  ["hangzhou", "Hangzhou", "杭州", "杭州", "hangzhou", 30.27, 120.15, "Asia/Shanghai"],
  ["chengdu", "Chengdu", "成都", "成都", "chengdu", 30.57, 104.07, "Asia/Shanghai"],
  ["chongqing", "Chongqing", "重庆", "重慶", "chongqing", 29.56, 106.55, "Asia/Shanghai"],
  ["nanjing", "Nanjing", "南京", "南京", "nanjing", 32.06, 118.80, "Asia/Shanghai"],
  ["wuhan", "Wuhan", "武汉", "武漢", "wuhan", 30.59, 114.31, "Asia/Shanghai"],
  ["xian", "Xi'an", "西安", "西安", "xian", 34.34, 108.94, "Asia/Shanghai"],
  ["suzhou", "Suzhou", "苏州", "蘇州", "suzhou", 31.30, 120.59, "Asia/Shanghai"],
  ["tianjin", "Tianjin", "天津", "天津", "tianjin", 39.08, 117.20, "Asia/Shanghai"],
  ["xiamen", "Xiamen", "厦门", "廈門", "xiamen", 24.48, 118.09, "Asia/Shanghai"],
  ["qingdao", "Qingdao", "青岛", "青島", "qingdao", 36.07, 120.38, "Asia/Shanghai"],
  ["dalian", "Dalian", "大连", "大連", "dalian", 38.91, 121.61, "Asia/Shanghai"],
  ["harbin", "Harbin", "哈尔滨", "哈爾濱", "haerbin", 45.80, 126.53, "Asia/Shanghai"],
  ["shenyang", "Shenyang", "沈阳", "瀋陽", "shenyang", 41.81, 123.43, "Asia/Shanghai"],
  ["changsha", "Changsha", "长沙", "長沙", "changsha", 28.23, 112.94, "Asia/Shanghai"],
  ["zhengzhou", "Zhengzhou", "郑州", "鄭州", "zhengzhou", 34.75, 113.63, "Asia/Shanghai"],
  ["kunming", "Kunming", "昆明", "昆明", "kunming", 25.04, 102.71, "Asia/Shanghai"],
  ["hefei", "Hefei", "合肥", "合肥", "hefei", 31.82, 117.23, "Asia/Shanghai"],
  ["fuzhou", "Fuzhou", "福州", "福州", "fuzhou", 26.07, 119.30, "Asia/Shanghai"],
  ["jinan", "Jinan", "济南", "濟南", "jinan", 36.65, 117.12, "Asia/Shanghai"],
  ["ningbo", "Ningbo", "宁波", "寧波", "ningbo", 29.87, 121.54, "Asia/Shanghai"],
  ["sanya", "Sanya", "三亚", "三亞", "sanya", 18.25, 109.51, "Asia/Shanghai"],
  ["lhasa", "Lhasa", "拉萨", "拉薩", "lasa", 29.65, 91.11, "Asia/Shanghai"],
  ["urumqi", "Urumqi", "乌鲁木齐", "烏魯木齊", "wulumuqi", 43.83, 87.62, "Asia/Urumqi"],
  ["hong-kong", "Hong Kong", "香港", "香港", "xianggang", 22.32, 114.17, "Asia/Hong_Kong"],
  ["macau", "Macau", "澳门", "澳門", "aomen", 22.20, 113.54, "Asia/Macau"],
  ["taipei", "Taipei", "台北", "臺北", "taibei", 25.03, 121.57, "Asia/Taipei"],
  ["taichung", "Taichung", "台中", "臺中", "taizhong", 24.15, 120.67, "Asia/Taipei"],
  ["kaohsiung", "Kaohsiung", "高雄", "高雄", "gaoxiong", 22.63, 120.30, "Asia/Taipei"],

  // East & Southeast Asia (20)
  ["tokyo", "Tokyo", "东京", "東京", "dongjing", 35.68, 139.65, "Asia/Tokyo"],
  ["osaka", "Osaka", "大阪", "大阪", "daban", 34.69, 135.50, "Asia/Tokyo"],
  ["kyoto", "Kyoto", "京都", "京都", "jingdu", 35.01, 135.77, "Asia/Tokyo"],
  ["sapporo", "Sapporo", "札幌", "札幌", "zhahuang", 43.06, 141.35, "Asia/Tokyo"],
  ["fukuoka", "Fukuoka", "福冈", "福岡", "fugang", 33.59, 130.40, "Asia/Tokyo"],
  ["naha", "Naha", "那霸", "那霸", "naba", 26.21, 127.68, "Asia/Tokyo"],
  ["seoul", "Seoul", "首尔", "首爾", "shouer", 37.57, 126.98, "Asia/Seoul"],
  ["busan", "Busan", "釜山", "釜山", "fushan", 35.18, 129.08, "Asia/Seoul"],
  ["singapore", "Singapore", "新加坡", "新加坡", "xinjiapo", 1.35, 103.82, "Asia/Singapore"],
  ["bangkok", "Bangkok", "曼谷", "曼谷", "mangu", 13.76, 100.50, "Asia/Bangkok"],
  ["kuala-lumpur", "Kuala Lumpur", "吉隆坡", "吉隆坡", "jilongpo", 3.14, 101.69, "Asia/Kuala_Lumpur"],
  ["jakarta", "Jakarta", "雅加达", "雅加達", "yajiada", -6.21, 106.85, "Asia/Jakarta"],
  ["bali", "Denpasar", "巴厘岛", "峇里島", "balidao", -8.65, 115.22, "Asia/Makassar"],
  ["manila", "Manila", "马尼拉", "馬尼拉", "manila", 14.60, 120.98, "Asia/Manila"],
  ["hanoi", "Hanoi", "河内", "河內", "henei", 21.03, 105.85, "Asia/Ho_Chi_Minh"],
  ["ho-chi-minh", "Ho Chi Minh City", "胡志明市", "胡志明市", "huzhiming", 10.82, 106.63, "Asia/Ho_Chi_Minh"],
  ["mumbai", "Mumbai", "孟买", "孟買", "mengmai", 19.08, 72.88, "Asia/Kolkata"],
  ["delhi", "New Delhi", "新德里", "新德里", "xindeli", 28.61, 77.21, "Asia/Kolkata"],
  ["bengaluru", "Bengaluru", "班加罗尔", "班加羅爾", "banjialuoer", 12.97, 77.59, "Asia/Kolkata"],
  ["kathmandu", "Kathmandu", "加德满都", "加德滿都", "jiademandu", 27.72, 85.32, "Asia/Kathmandu"],

  // Middle East & Africa (10)
  ["dubai", "Dubai", "迪拜", "杜拜", "dibai", 25.20, 55.27, "Asia/Dubai"],
  ["riyadh", "Riyadh", "利雅得", "利雅德", "liyade", 24.71, 46.68, "Asia/Riyadh"],
  ["doha", "Doha", "多哈", "多哈", "duoha", 25.29, 51.53, "Asia/Qatar"],
  ["tel-aviv", "Tel Aviv", "特拉维夫", "特拉維夫", "telaweifu", 32.09, 34.78, "Asia/Jerusalem"],
  ["istanbul", "Istanbul", "伊斯坦布尔", "伊斯坦堡", "yisitanbuer", 41.01, 28.98, "Europe/Istanbul"],
  ["cairo", "Cairo", "开罗", "開羅", "kailuo", 30.04, 31.24, "Africa/Cairo"],
  ["johannesburg", "Johannesburg", "约翰内斯堡", "約翰尼斯堡", "yuehanneisibao", -26.20, 28.05, "Africa/Johannesburg"],
  ["cape-town", "Cape Town", "开普敦", "開普敦", "kaipudun", -33.92, 18.42, "Africa/Johannesburg"],
  ["nairobi", "Nairobi", "内罗毕", "奈洛比", "neiluobi", -1.29, 36.82, "Africa/Nairobi"],
  ["casablanca", "Casablanca", "卡萨布兰卡", "卡薩布蘭卡", "kasabulanka", 33.57, -7.59, "Africa/Casablanca"],

  // Europe (24)
  ["london", "London", "伦敦", "倫敦", "lundun", 51.51, -0.13, "Europe/London"],
  ["edinburgh", "Edinburgh", "爱丁堡", "愛丁堡", "aidingbao", 55.95, -3.19, "Europe/London"],
  ["dublin", "Dublin", "都柏林", "都柏林", "doubailin", 53.35, -6.26, "Europe/Dublin"],
  ["paris", "Paris", "巴黎", "巴黎", "bali", 48.86, 2.35, "Europe/Paris"],
  ["berlin", "Berlin", "柏林", "柏林", "bolin", 52.52, 13.41, "Europe/Berlin"],
  ["munich", "Munich", "慕尼黑", "慕尼黑", "munihei", 48.14, 11.58, "Europe/Berlin"],
  ["frankfurt", "Frankfurt", "法兰克福", "法蘭克福", "falankefu", 50.11, 8.68, "Europe/Berlin"],
  ["zurich", "Zurich", "苏黎世", "蘇黎世", "sulishi", 47.37, 8.54, "Europe/Zurich"],
  ["geneva", "Geneva", "日内瓦", "日內瓦", "rineiwa", 46.20, 6.14, "Europe/Zurich"],
  ["amsterdam", "Amsterdam", "阿姆斯特丹", "阿姆斯特丹", "amusitedan", 52.37, 4.90, "Europe/Amsterdam"],
  ["brussels", "Brussels", "布鲁塞尔", "布魯塞爾", "bulusaier", 50.85, 4.35, "Europe/Brussels"],
  ["madrid", "Madrid", "马德里", "馬德里", "madeli", 40.42, -3.70, "Europe/Madrid"],
  ["barcelona", "Barcelona", "巴塞罗那", "巴塞隆納", "basailuona", 41.39, 2.17, "Europe/Madrid"],
  ["lisbon", "Lisbon", "里斯本", "里斯本", "lisiben", 38.72, -9.14, "Europe/Lisbon"],
  ["rome", "Rome", "罗马", "羅馬", "luoma", 41.90, 12.50, "Europe/Rome"],
  ["milan", "Milan", "米兰", "米蘭", "milan", 45.46, 9.19, "Europe/Rome"],
  ["vienna", "Vienna", "维也纳", "維也納", "weiyena", 48.21, 16.37, "Europe/Vienna"],
  ["prague", "Prague", "布拉格", "布拉格", "bulage", 50.08, 14.44, "Europe/Prague"],
  ["warsaw", "Warsaw", "华沙", "華沙", "huasha", 52.23, 21.01, "Europe/Warsaw"],
  ["stockholm", "Stockholm", "斯德哥尔摩", "斯德哥爾摩", "sidegeermo", 59.33, 18.07, "Europe/Stockholm"],
  ["oslo", "Oslo", "奥斯陆", "奧斯陸", "aosilu", 59.91, 10.75, "Europe/Oslo"],
  ["helsinki", "Helsinki", "赫尔辛基", "赫爾辛基", "heerxinji", 60.17, 24.94, "Europe/Helsinki"],
  ["copenhagen", "Copenhagen", "哥本哈根", "哥本哈根", "gebenhagen", 55.68, 12.57, "Europe/Copenhagen"],
  ["reykjavik", "Reykjavik", "雷克雅未克", "雷克雅維克", "leikeyaweike", 64.15, -21.94, "Atlantic/Reykjavik"],
  ["athens", "Athens", "雅典", "雅典", "yadian", 37.98, 23.73, "Europe/Athens"],
  ["moscow", "Moscow", "莫斯科", "莫斯科", "mosike", 55.76, 37.62, "Europe/Moscow"],
  ["tromso", "Tromsø", "特罗姆瑟", "特羅姆瑟", "teluomuse", 69.65, 18.96, "Europe/Oslo"],

  // Americas (23)
  ["new-york", "New York", "纽约", "紐約", "niuyue", 40.71, -74.01, "America/New_York"],
  ["boston", "Boston", "波士顿", "波士頓", "boshidun", 42.36, -71.06, "America/New_York"],
  ["washington", "Washington, D.C.", "华盛顿", "華盛頓", "huashengdun", 38.91, -77.04, "America/New_York"],
  ["miami", "Miami", "迈阿密", "邁阿密", "maiami", 25.76, -80.19, "America/New_York"],
  ["atlanta", "Atlanta", "亚特兰大", "亞特蘭大", "yatelanda", 33.75, -84.39, "America/New_York"],
  ["chicago", "Chicago", "芝加哥", "芝加哥", "zhijiage", 41.88, -87.63, "America/Chicago"],
  ["austin", "Austin", "奥斯汀", "奧斯汀", "aositing", 30.27, -97.74, "America/Chicago"],
  ["dallas", "Dallas", "达拉斯", "達拉斯", "dalasi", 32.78, -96.80, "America/Chicago"],
  ["denver", "Denver", "丹佛", "丹佛", "danfo", 39.74, -104.99, "America/Denver"],
  ["phoenix", "Phoenix", "菲尼克斯", "鳳凰城", "feinikesi", 33.45, -112.07, "America/Phoenix"],
  ["san-francisco", "San Francisco", "旧金山", "舊金山", "jiujinshan", 37.77, -122.42, "America/Los_Angeles"],
  ["cupertino", "Cupertino", "库比蒂诺", "庫比蒂諾", "kubidinuo", 37.32, -122.03, "America/Los_Angeles"],
  ["los-angeles", "Los Angeles", "洛杉矶", "洛杉磯", "luoshanji", 34.05, -118.24, "America/Los_Angeles"],
  ["seattle", "Seattle", "西雅图", "西雅圖", "xiyatu", 47.61, -122.33, "America/Los_Angeles"],
  ["honolulu", "Honolulu", "檀香山", "檀香山", "tanxiangshan", 21.31, -157.86, "Pacific/Honolulu"],
  ["anchorage", "Anchorage", "安克雷奇", "安克拉治", "ankeleiqi", 61.22, -149.90, "America/Anchorage"],
  ["toronto", "Toronto", "多伦多", "多倫多", "duolunduo", 43.65, -79.38, "America/Toronto"],
  ["vancouver", "Vancouver", "温哥华", "溫哥華", "wengehua", 49.28, -123.12, "America/Vancouver"],
  ["montreal", "Montreal", "蒙特利尔", "蒙特婁", "mengtelier", 45.50, -73.57, "America/Toronto"],
  ["mexico-city", "Mexico City", "墨西哥城", "墨西哥城", "moxigecheng", 19.43, -99.13, "America/Mexico_City"],
  ["sao-paulo", "São Paulo", "圣保罗", "聖保羅", "shengbaoluo", -23.55, -46.63, "America/Sao_Paulo"],
  ["buenos-aires", "Buenos Aires", "布宜诺斯艾利斯", "布宜諾斯艾利斯", "buyinuosiailisi", -34.60, -58.38, "America/Argentina/Buenos_Aires"],
  ["santiago", "Santiago", "圣地亚哥", "聖地牙哥", "shengdiyage", -33.45, -70.67, "America/Santiago"],
  ["lima", "Lima", "利马", "利馬", "lima", -12.05, -77.04, "America/Lima"],
  ["bogota", "Bogotá", "波哥大", "波哥大", "bogeda", 4.71, -74.07, "America/Bogota"],

  // Oceania (6)
  ["sydney", "Sydney", "悉尼", "雪梨", "xini", -33.87, 151.21, "Australia/Sydney"],
  ["melbourne", "Melbourne", "墨尔本", "墨爾本", "moerben", -37.81, 144.96, "Australia/Melbourne"],
  ["brisbane", "Brisbane", "布里斯班", "布里斯本", "bulisiban", -27.47, 153.03, "Australia/Brisbane"],
  ["perth", "Perth", "珀斯", "伯斯", "posi", -31.95, 115.86, "Australia/Perth"],
  ["auckland", "Auckland", "奥克兰", "奧克蘭", "aokelan", -36.85, 174.76, "Pacific/Auckland"],
  ["queenstown", "Queenstown", "皇后镇", "皇后鎮", "huanghouzhen", -45.03, 168.66, "Pacific/Auckland"],
];

export const BUNDLED_CITIES: readonly CityEntry[] = RAW_CITIES.map(
  ([slug, en, hans, hant, pinyin, lat, lon, tz]) => ({ slug, en, hans, hant, pinyin, lat, lon, tz }),
);

export function cityDisplayName(city: CityEntry, lang: DialLanguage): string {
  if (lang === "zh-Hant") return city.hant;
  if (lang === "zh-Hans") return city.hans;
  return city.en;
}

export function cityBySlug(slug: string): CityEntry | null {
  const low = slug.trim().toLowerCase();
  return BUNDLED_CITIES.find((c) => c.slug === low) ?? null;
}

/** Synchronous zero-prompt onboarding via IANA timezone with UTC-offset fallback (spec §8b.3). */
export function defaultCityForTimeZone(tz: string, utcOffsetHours?: number): CityEntry {
  const exact = BUNDLED_CITIES.find((c) => c.tz === tz);
  if (exact) return exact;
  const off = utcOffsetHours ?? -new Date().getTimezoneOffset() / 60;
  if (off >= 8.5) return cityBySlug("tokyo")!;
  if (off >= 5) return cityBySlug("shanghai")!;
  if (off >= -2) return cityBySlug("london")!;
  return cityBySlug("new-york")!;
}

/** Synchronous multi-language search (en / zh-Hans / zh-Hant / pinyin), ranked exact-prefix first. */
export function searchBundledCities(query: string, limit = 12): CityEntry[] {
  const q = query.trim().toLowerCase();
  if (!q) return BUNDLED_CITIES.slice(0, limit);
  const scored: { city: CityEntry; rank: number }[] = [];
  for (const c of BUNDLED_CITIES) {
    const fields = [c.en.toLowerCase(), c.hans, c.hant, c.pinyin, c.slug];
    let best = 99;
    for (const f of fields) {
      if (f === q) best = Math.min(best, 0);
      else if (f.startsWith(q)) best = Math.min(best, 1);
      else if (f.includes(q)) best = Math.min(best, 2);
    }
    if (best < 99) scored.push({ city: c, rank: best });
  }
  scored.sort((a, b) => a.rank - b.rank);
  return scored.slice(0, limit).map((s) => s.city);
}

/** Returns the nearest bundled city within `maxKm` (default 50 km), else null. */
export function nearestBundledCity(lat: number, lon: number, maxKm = 50): CityEntry | null {
  let best: CityEntry | null = null;
  let bestMeters = maxKm * 1000;
  for (const c of BUNDLED_CITIES) {
    const d = distanceMeters(lat, lon, c.lat, c.lon);
    if (d <= bestMeters) {
      bestMeters = d;
      best = c;
    }
  }
  return best;
}

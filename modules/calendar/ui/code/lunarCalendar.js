// SPDX-License-Identifier: GPL-3.0-or-later
// Deterministic 1900-2100 Chinese Lunisolar Calendar, 24 Solar Terms, and
// Traditional Festivals matching Windows 11 26H2 Additional Calendar rules.
.pragma library

const LUNAR_INFO = [
    0x04bd8, 0x04ae0, 0x0a570, 0x054d5, 0x0d260, 0x0d950, 0x16554, 0x056a0, 0x09ad0, 0x055d2,
    0x04ae0, 0x0a5b6, 0x0a4d0, 0x0d250, 0x1d255, 0x0b540, 0x0d6a0, 0x0ada2, 0x095b0, 0x14977,
    0x04970, 0x0a4b0, 0x0b4b5, 0x06a50, 0x06d40, 0x1ab54, 0x02b60, 0x09570, 0x052f2, 0x04970,
    0x06566, 0x0d4a0, 0x0ea50, 0x06e95, 0x05ad0, 0x02b60, 0x186e3, 0x092e0, 0x1c8d7, 0x0c950,
    0x0d4a0, 0x1d8a6, 0x0b550, 0x056a0, 0x1a5b4, 0x025d0, 0x092d0, 0x0d2b2, 0x0a950, 0x0b557,
    0x06ca0, 0x0b550, 0x15355, 0x04da0, 0x0a5b0, 0x14573, 0x052b0, 0x0a9a8, 0x0e950, 0x06aa0,
    0x0aea6, 0x0ab50, 0x04b60, 0x0aae4, 0x0a570, 0x05260, 0x0f263, 0x0d950, 0x05b57, 0x056a0,
    0x096d0, 0x04dd5, 0x04ad0, 0x0a4d0, 0x0d4d4, 0x0d250, 0x0d558, 0x0b540, 0x0b6a0, 0x195a6,
    0x095b0, 0x049b0, 0x0a974, 0x0a4b0, 0x0b27a, 0x06a50, 0x06d40, 0x0af46, 0x0ab60, 0x09570,
    0x04af5, 0x04970, 0x064b0, 0x074a3, 0x0ea50, 0x06b58, 0x05ac0, 0x0ab60, 0x096d5, 0x092e0,
    0x0c960, 0x0d954, 0x0d4a0, 0x0da50, 0x07552, 0x056a0, 0x0abb7, 0x025d0, 0x092d0, 0x0cab5,
    0x0a950, 0x0b4a0, 0x0baa4, 0x0ad50, 0x055d9, 0x04ba0, 0x0a5b0, 0x15176, 0x052b0, 0x0a930,
    0x07954, 0x06aa0, 0x0ad50, 0x05b52, 0x04b60, 0x0a6e6, 0x0a4e0, 0x0d260, 0x0ea65, 0x0d530,
    0x05aa0, 0x076a3, 0x096d0, 0x04afb, 0x04ad0, 0x0a4d0, 0x1d0b6, 0x0d250, 0x0d520, 0x0dd45,
    0x0b5a0, 0x056d0, 0x055b2, 0x049b0, 0x0a577, 0x0a4b0, 0x0aa50, 0x1b255, 0x06d20, 0x0ada0,
    0x14b63, 0x09370, 0x049f8, 0x04970, 0x064b0, 0x168a6, 0x0ea50, 0x06aa0, 0x1a6c4, 0x0aae0,
    0x092e0, 0x0d2e3, 0x0c960, 0x0d557, 0x0d4a0, 0x0da50, 0x05d55, 0x056a0, 0x0a6d0, 0x055d4,
    0x052d0, 0x0a9b8, 0x0a950, 0x0b4a0, 0x0b6a6, 0x0ad50, 0x055a0, 0x0aba4, 0x0a5b0, 0x052b0,
    0x0b273, 0x06930, 0x07337, 0x06aa0, 0x0ad50, 0x14b55, 0x04b60, 0x0a570, 0x054e4, 0x0d160,
    0x0e968, 0x0d520, 0x0daa0, 0x16aa6, 0x056d0, 0x04ae0, 0x0a9d4, 0x0a2d0, 0x0d150, 0x0f252,
    0x0d520
];

const SOLAR_TERM_OFFSETS = [
    0, 21208, 42467, 63836, 85337, 107014, 128867, 150921, 173149, 195551, 218072, 240693,
    263343, 285989, 308563, 331033, 353350, 375494, 397447, 419210, 440795, 462224, 483532, 504758
];

const STEMS = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"];
const BRANCHES = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"];

const MONTHS_HANS = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "腊月"];
const MONTHS_HANT = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "臘月"];

const DAYS_TEXT = [
    "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
    "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
    "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
];

const TERMS_HANS = [
    "小寒", "大寒", "立春", "雨水", "惊蛰", "春分", "清明", "谷雨",
    "立夏", "小满", "芒种", "夏至", "小暑", "大暑", "立秋", "处暑",
    "白露", "秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至"
];

const TERMS_HANT = [
    "小寒", "大寒", "立春", "雨水", "驚蟄", "春分", "清明", "穀雨",
    "立夏", "小滿", "芒種", "夏至", "小暑", "大暑", "立秋", "處暑",
    "白露", "秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至"
];

function isTraditionalChinese(localeName) {
    return /^zh[_-](?:tw|hk|mo|hant)/i.test(String(localeName || ""));
}

function isChineseLunarActive(configMode, localeName) {
    const mode = String(configMode || "auto").trim().toLowerCase();
    if (mode === "none" || mode === "off" || mode === "false")
        return false;
    if (mode === "chineselunar" || mode === "lunar")
        return true;
    return /^zh(?:[_-]|$)/i.test(String(localeName || ""));
}

function leapMonth(y) {
    return LUNAR_INFO[y - 1900] & 0xf;
}

function leapDays(y) {
    const lm = leapMonth(y);
    if (!lm) return 0;
    return (LUNAR_INFO[y - 1900] & 0x10000) ? 30 : 29;
}

function monthDays(y, m) {
    return (LUNAR_INFO[y - 1900] & (0x10000 >> m)) ? 30 : 29;
}

function lunarYearDays(y) {
    let sum = 348;
    const info = LUNAR_INFO[y - 1900];
    for (let i = 0x8000; i > 0x8; i >>= 1) {
        if (info & i) sum += 1;
    }
    return sum + leapDays(y);
}

function solarTermDay(y, index) {
    const ms = 31556925974.7 * (y - 1900) + SOLAR_TERM_OFFSETS[index] * 60000
        + Date.UTC(1900, 0, 6, 2, 5);
    return new Date(ms).getUTCDate();
}

function solarTermName(y, mZeroBased, d, hant) {
    if (y < 1900 || y > 2100) return "";
    const terms = hant ? TERMS_HANT : TERMS_HANS;
    const idxA = mZeroBased * 2;
    if (d === solarTermDay(y, idxA)) return terms[idxA];
    const idxB = idxA + 1;
    if (d === solarTermDay(y, idxB)) return terms[idxB];
    return "";
}

function computeLunar(date) {
    if (!date || isNaN(date.getTime())) return null;
    const gy = date.getFullYear();
    const gm = date.getMonth();
    const gd = date.getDate();
    if (gy < 1900 || gy > 2100) return null;

    let offset = Math.round((Date.UTC(gy, gm, gd) - Date.UTC(1900, 0, 31)) / 86400000);
    if (offset < 0) return null;

    let year = 1900;
    while (year <= 2100 && offset > 0) {
        const yd = lunarYearDays(year);
        if (offset < yd) break;
        offset -= yd;
        year++;
    }
    if (year > 2100) return null;

    const leap = leapMonth(year);
    let isLeap = false;
    let month = 1;
    while (month <= 12 && offset > 0) {
        let md = 0;
        if (leap > 0 && month === (leap + 1) && !isLeap) {
            --month;
            isLeap = true;
            md = leapDays(year);
        } else {
            md = monthDays(year, month);
        }
        if (isLeap && month === (leap + 1))
            isLeap = false;
        if (offset < md) break;
        offset -= md;
        month++;
    }
    if (offset === 0 && leap > 0 && month === leap + 1) {
        if (isLeap) isLeap = false;
        else { isLeap = true; --month; }
    }
    const day = offset + 1;
    const maxDay = isLeap ? leapDays(year) : monthDays(year, month);
    return { year: year, month: month, day: day, isLeap: isLeap, maxDay: maxDay };
}

function festivalLabel(gy, gmZeroBased, gd, lunar, hant, regionName) {
    if (lunar && !lunar.isLeap) {
        if (lunar.month === 1 && lunar.day === 1) return hant ? "春節" : "春节";
        if (lunar.month === 1 && lunar.day === 15) return hant ? "元宵" : "元宵";
        if (lunar.month === 2 && lunar.day === 2) return hant ? "龍頭" : "龙头";
        if (lunar.month === 5 && lunar.day === 5) return "端午";
        if (lunar.month === 7 && lunar.day === 7) return "七夕";
        if (lunar.month === 7 && lunar.day === 15) return "中元";
        if (lunar.month === 8 && lunar.day === 15) return "中秋";
        if (lunar.month === 9 && lunar.day === 9) return hant ? "重陽" : "重阳";
        if (lunar.month === 12 && lunar.day === 8) return hant ? "臘八" : "腊八";
        if (lunar.month === 12 && lunar.day === lunar.maxDay) return "除夕";
    }
    const m = gmZeroBased + 1;
    if (m === 1 && gd === 1) return "元旦";
    // These existing cultural short labels are mainland-specific.
    // Other regional public holidays are supplied by the KDE plugin.
    if (/^zh[_-](?:hans[_-])?cn$/i.test(String(regionName || ""))) {
        if (m === 5 && gd === 1) return hant ? "勞動節" : "五一";
        if (m === 10 && gd === 1) return hant ? "國慶" : "国庆";
    }
    return "";
}

function headerSubtitle(date, localeName) {
    const lunar = computeLunar(date);
    if (!lunar) return "";
    const hant = isTraditionalChinese(localeName);
    const months = hant ? MONTHS_HANT : MONTHS_HANS;
    const cyc = STEMS[(lunar.year - 4) % 10] + BRANCHES[(lunar.year - 4) % 12] + "年";
    const leapPrefix = lunar.isLeap ? (hant ? "閏" : "闰") : "";
    const mText = months[lunar.month - 1] || "";
    const dText = DAYS_TEXT[lunar.day - 1] || "";
    return cyc + leapPrefix + mText + dText;
}

function cellSubtitle(date, localeName, regionName = localeName) {
    const lunar = computeLunar(date);
    if (!lunar) return { text: "", highlight: false };
    const hant = isTraditionalChinese(localeName);
    const gy = date.getFullYear();
    const gm = date.getMonth();
    const gd = date.getDate();

    const fest = festivalLabel(gy, gm, gd, lunar, hant, regionName);
    if (fest.length > 0)
        return { text: fest, highlight: true };

    const term = solarTermName(gy, gm, gd, hant);
    if (term.length > 0)
        return { text: term, highlight: true };

    if (lunar.day === 1) {
        const months = hant ? MONTHS_HANT : MONTHS_HANS;
        const leapPrefix = lunar.isLeap ? (hant ? "閏" : "闰") : "";
        return { text: leapPrefix + (months[lunar.month - 1] || ""), highlight: false };
    }
    return { text: DAYS_TEXT[lunar.day - 1] || "", highlight: false };
}

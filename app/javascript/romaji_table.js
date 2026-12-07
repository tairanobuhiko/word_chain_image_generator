import { romajiToHiraganaMap } from "romajiToHiraganaMap";

// 【ローマ字表】（#87）行は子音、列は母音（A・I・U・E・O）でそろえる。ひらがなは対応表（romajiToHiraganaMap）から引く
// prefixes: その行の子音の書き方。はじめのものが基本で、基本の書き方と同じひらがなになるほかの書き方も、同じマスに並べる
// special: 母音で終わらないもの（ん・ー）。5 つの列をまとめた 1 マスで出す
// 「っ」の行は表に出さず、表の下の 1 行（.romaji-note）で伝える
const VOWELS = ["a", "i", "u", "e", "o"];

export const ROMAJI_TABLE_SECTIONS = [
  {
    title: "清音",
    rows: [
      { label: "あ", prefixes: [""] },
      { label: "K", prefixes: ["k"] },
      { label: "S", prefixes: ["s", "sh"] },
      { label: "T", prefixes: ["t", "ch", "ts"] },
      { label: "N", prefixes: ["n"] },
      { label: "H", prefixes: ["h", "f"] },
      { label: "M", prefixes: ["m"] },
      { label: "Y", prefixes: ["y"] },
      { label: "R", prefixes: ["r"] },
      { label: "W", prefixes: ["w"] },
      { label: "ん", special: ["nn", "n"] },
    ],
  },
  {
    title: "濁音・半濁音",
    rows: [
      { label: "G", prefixes: ["g"] },
      { label: "Z", prefixes: ["z", "j"] },
      { label: "D", prefixes: ["d"] },
      { label: "B", prefixes: ["b"] },
      { label: "P", prefixes: ["p"] },
    ],
  },
  {
    title: "拗音",
    rows: [
      { label: "KY", prefixes: ["ky"] },
      { label: "SH", prefixes: ["sy", "sh"] },
      { label: "CH", prefixes: ["ty", "ch"] },
      { label: "NY", prefixes: ["ny"] },
      { label: "HY", prefixes: ["hy"] },
      { label: "MY", prefixes: ["my"] },
      { label: "RY", prefixes: ["ry"] },
      { label: "GY", prefixes: ["gy"] },
      { label: "J", prefixes: ["zy", "j"] },
      { label: "BY", prefixes: ["by"] },
      { label: "PY", prefixes: ["py"] },
      { label: "DY", prefixes: ["dy"] },
    ],
  },
  {
    title: "そのほか",
    rows: [
      { label: "F", prefixes: ["f"] },
      { label: "V", prefixes: ["v"] },
      { label: "TH", prefixes: ["th"] },
      { label: "DH", prefixes: ["dh"] },
      { label: "X", prefixes: ["x", "l"] },
      { label: "XY", prefixes: ["xy", "ly"] },
      { label: "ー", special: ["-"] },
    ],
  },
];

// マスの中身。ひらがなと、そのひらがなになる書き方（大文字、「 / 」でつなぐ）。ない組み合わせは空
function cellFor(prefixes, vowel) {
  const kana = romajiToHiraganaMap[prefixes[0] + vowel];
  if (!kana) return { kana: "", keys: "" };
  const keys = prefixes
    .map((prefix) => prefix + vowel)
    .filter((romaji) => romajiToHiraganaMap[romaji] === kana)
    .map((romaji) => romaji.toUpperCase());
  return { kana, keys: keys.join(" / ") };
}

function appendCell(row, { kana, keys }, colSpan = 1) {
  const cell = row.insertCell();
  cell.colSpan = colSpan;
  if (!kana) return;
  const kanaElement = document.createElement("span");
  kanaElement.className = "romaji-kana";
  kanaElement.textContent = kana;
  const keysElement = document.createElement("span");
  keysElement.className = "romaji-keys";
  keysElement.textContent = keys;
  cell.append(kanaElement, keysElement);
}

export function buildRomajiTable(table) {
  const head = table.querySelector("thead");
  const body = table.querySelector("tbody");
  head.replaceChildren();
  body.replaceChildren();

  const headRow = head.insertRow();
  headRow.appendChild(document.createElement("th"));
  VOWELS.forEach((vowel) => {
    const th = document.createElement("th");
    th.textContent = vowel.toUpperCase();
    headRow.appendChild(th);
  });

  ROMAJI_TABLE_SECTIONS.forEach(({ title, rows }) => {
    const sectionRow = body.insertRow();
    const sectionCell = document.createElement("th");
    sectionCell.colSpan = VOWELS.length + 1;
    sectionCell.className = "romaji-section";
    sectionCell.textContent = title;
    sectionRow.appendChild(sectionCell);

    rows.forEach(({ label, prefixes, special }) => {
      const row = body.insertRow();
      const labelCell = document.createElement("th");
      labelCell.textContent = label;
      row.appendChild(labelCell);
      if (special) {
        row.className = "romaji-row-special";
        const kana = romajiToHiraganaMap[special[0]];
        const keys = special.filter((romaji) => romajiToHiraganaMap[romaji] === kana).map((romaji) => romaji.toUpperCase());
        appendCell(row, { kana, keys: keys.join(" / ") }, VOWELS.length);
      } else {
        VOWELS.forEach((vowel) => appendCell(row, cellFor(prefixes, vowel)));
      }
    });
  });
}

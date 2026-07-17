import {
  GlobalWorkerOptions,
  PasswordResponses,
  getDocument,
} from "./vendor/pdf.min.js";
import { bankRegistry, bankRegistryMetadata } from "./bank-registry.js";

GlobalWorkerOptions.workerSrc = new URL(
  "./vendor/pdf.worker.min.js",
  import.meta.url,
).href;

const MAX_FILE_BYTES = 25 * 1024 * 1024;
const LARGE_SPEND_PAISE = 500000;
const IDLE_CLEAR_MS = 15 * 60 * 1000;
const MAX_RENDERED_TRANSACTIONS = 300;

const CATEGORY_DEFINITIONS = [
  ["transfers", "Transfers", "#0072b2"],
  ["loansAndEmi", "Loans & EMI", "#9a4e00"],
  ["rentAndHousing", "Rent & housing", "#6f4e7c"],
  ["cashWithdrawal", "Cash withdrawal", "#6b5b95"],
  ["homeAndHardware", "Home & hardware", "#8a5a00"],
  ["foodAndDining", "Food & dining", "#d55e00"],
  ["groceries", "Groceries", "#009e73"],
  ["creditCardPayment", "Credit card payment", "#8c3e74"],
  ["utilities", "Utilities & recharge", "#277da1"],
  ["medical", "Medical", "#b53b56"],
  ["fuel", "Fuel", "#e06c00"],
  ["transport", "Transport & tolls", "#4477aa"],
  ["shopping", "Shopping", "#aa3377"],
  ["entertainment", "Entertainment", "#7a5195"],
  ["education", "Education", "#3366aa"],
  ["insurance", "Insurance", "#228833"],
  ["governmentAndFees", "Government & fees", "#666666"],
  ["income", "Income", "#0d844c"],
  ["interest", "Interest", "#187c65"],
  ["refund", "Refund", "#3b7e57"],
  ["other", "Other", "#777777"],
].map(([key, label, color]) => ({ key, label, color }));

const CATEGORY_BY_KEY = new Map(
  CATEGORY_DEFINITIONS.map((category) => [category.key, category]),
);

const debitRules = [
  ["fuel", ["FUEL", "PETROL", "DIESEL", "INDIAN OIL", "BHARAT PETROLEUM", "HINDUSTAN PETROLEUM", "SHELL"]],
  ["cashWithdrawal", ["ATM-CASH", "ATM CASH", "CASH WDL", "CWDR", "ATM WITHDRAWAL"]],
  ["medical", ["MEDICAL", "MEDICALS", "PHARMACY", "HOSPITAL", "CLINIC", "APOLLO", "LABORATORY", "DIAGNOSTIC"]],
  ["groceries", ["INSTAMART", "BIGBASKET", "BLINKIT", "ZEPTO", "GROCERY", "MART", "SUPERMARKET", "HYPERMARKET", "KISANSHOP"]],
  ["foodAndDining", ["RESTAURANT", "HOTEL", "DHABA", "TIFFIN", "CAFE", "COFFEE", "SWIGGY", "ZOMATO", "FOOD", "BAKERY"]],
  ["homeAndHardware", ["HARDWARE", "FURNITURE", "ELECTRICALS", "PLUMBING", "PAINTS", "HOME CENTRE", "IKEA"]],
  ["utilities", ["AIRTEL", "JIO", "TATA PLAY", "BROADBAND", "RECHARGE", "BESCOM", "ELECTRICITY", "WATER BILL", "GAS BILL", "DTH"]],
  ["creditCardPayment", ["CREDIT CARD", "CC PAYMENT", "AMERICAN EXPRESS", "HDFC CARD", "ICICI CARD", "SBI CARD"]],
  ["loansAndEmi", ["ACH-DR", "NACH", "EMI", "LOAN", "MORTGAGE", "ECS DEBIT"]],
  ["rentAndHousing", ["RENT", "PROPERTIES", "APARTMENT", "HOUSING"]],
  ["insurance", ["INSURANCE", "LIC", "GENERAL INS", "HEALTH INS"]],
  ["transport", ["FASTAG", "TOLL", "UBER", "OLA", "RAPIDO", "METRO", "RAILWAY", "IRCTC", "AIRLINES", "AIRPORT"]],
  ["shopping", ["AMAZON", "FLIPKART", "MYNTRA", "AJIO", "MEESHO", "SHOPPING", "RETAIL", "EKART"]],
  ["entertainment", ["NETFLIX", "PRIME VIDEO", "HOTSTAR", "SPOTIFY", "BOOKMYSHOW", "CINEMA", "STEAM"]],
  ["education", ["SCHOOL", "COLLEGE", "UNIVERSITY", "TUITION", "COURSE", "EDUCATION"]],
  ["governmentAndFees", ["GOVT", "GOVERNMENT", "TAX", "GST", "ARCHAEOLOGICAL SURVEY", "PASSPORT", "REGISTRATION FEE"]],
];

const $ = (selector) => document.querySelector(selector);

const elements = {
  startView: $("#start-view"),
  processingView: $("#processing-view"),
  errorView: $("#error-view"),
  dashboardView: $("#dashboard-view"),
  pdfInput: $("#pdf-input"),
  dropZone: $("#drop-zone"),
  choosePdfButton: $("#choose-pdf-button"),
  errorChooseButton: $("#error-choose-button"),
  sampleButton: $("#sample-button"),
  clearButton: $("#clear-button"),
  inlineClearButton: $("#inline-clear-button"),
  errorResetButton: $("#error-reset-button"),
  processingTitle: $("#processing-title"),
  processingDetail: $("#processing-detail"),
  errorMessage: $("#error-message"),
  bankCount: $("#bank-count"),
  analysisFile: $("#analysis-file"),
  analysisBank: $("#analysis-bank"),
  analysisPeriod: $("#analysis-period"),
  qualityBadge: $("#quality-badge"),
  autoClearStatus: $("#auto-clear-status"),
  warningList: $("#warning-list"),
  metricSpent: $("#metric-spent"),
  metricReceived: $("#metric-received"),
  metricOpening: $("#metric-opening"),
  metricClosing: $("#metric-closing"),
  categoryChart: $("#category-chart"),
  dailyChart: $("#daily-chart"),
  dailySummary: $("#daily-summary"),
  largeSpends: $("#large-spends"),
  searchInput: $("#search-input"),
  categoryFilter: $("#category-filter"),
  directionFilter: $("#direction-filter"),
  transactionBody: $("#transaction-body"),
  transactionCount: $("#transaction-count"),
  noResults: $("#no-results"),
  passwordDialog: $("#password-dialog"),
  passwordForm: $("#password-form"),
  passwordInput: $("#password-input"),
  passwordMessage: $("#password-message"),
  passwordCancel: $("#password-cancel"),
  liveRegion: $("#live-region"),
};

const state = {
  analysis: null,
  sourceBytes: null,
  loadingTask: null,
  passwordUpdate: null,
  userCancelled: false,
  idleTimer: null,
  searchTimer: null,
};

const currencyFormatter = new Intl.NumberFormat("en-IN", {
  style: "currency",
  currency: "INR",
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});
const dateFormatter = new Intl.DateTimeFormat("en-IN", {
  day: "numeric",
  month: "short",
  year: "numeric",
});
const shortDateFormatter = new Intl.DateTimeFormat("en-IN", {
  day: "numeric",
  month: "short",
});

const DATE_AT_START =
  /^\s*(\d{2}[-/]\d{2}[-/]\d{2,4}|\d{2}[-\s](?:JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC)[-\s]\d{2,4}|\d{4}-\d{2}-\d{2})\b(.*)$/i;
const MONEY_SOURCE =
  String.raw`(?:[-−]\s*)?(?:₹\s*)?\(?(?:\d{1,3}(?:,\d{2,3})+|\d+)\.\d{2}\)?(?:\s*(?:CR|DR))?`;

const SAMPLE_TEXT = `
AXIS BANK LTD
Statement of Axis Account No: XXXXX4321
IFSC Code: UTIB0001234
Statement period (From: 01-07-2026 To: 07-07-2026)
Tran Date Chq No Particulars Debit Credit Balance Init. Br
OPENING BALANCE 100000.00
NEFT/BANKREF100/ACME SOFTWARE PVT LTD/BANK/SALARY
01-07-2026 SALARY FOR JUL 2026 25000.00 125000.00 100
UPI/P2M/100000000001/GREEN MART/Payment/BANK
02-07-2026 GROCERIES 1200.00 123800.00 100
UPI/P2M/100000000002/ORBIT FUEL STATION/Payment/BANK
03-07-2026 FUEL 2200.00 121600.00 100
CLG/100001/SUNRISE PROPERTIES/BANK
04-07-2026 RENT 15000.00 106600.00 100
UPI/P2M/100000000003/MEDICARE PHARMACY/Payment/BANK
05-07-2026 MEDICALS 350.00 106250.00 100
UPI/P2M/100000000004/SAMPLE CAFE/Payment/BANK
05-07-2026 FOOD 650.00 105600.00 100
UPI/P2M/100000000005/CITY ELECTRICITY/Payment/BANK
06-07-2026 BILL 1800.00 103800.00 100
IMPS/P2A/100000000006/SAMPLE RECIPIENT/BANK
07-07-2026 TRANSFER 5000.00 98800.00 100
TRANSACTION TOTAL 26200.00 25000.00
CLOSING BALANCE 98800.00
+++ End of Statement ++++
`;

initialize();

function initialize() {
  elements.bankCount.textContent = String(bankRegistry.length);
  populateCategoryFilter();
  bindEvents();
  setView("start");
}

function bindEvents() {
  elements.pdfInput.addEventListener("change", () => {
    const [file] = elements.pdfInput.files;
    if (file) void handleFile(file);
  });
  elements.choosePdfButton.addEventListener("click", (event) => {
    event.stopPropagation();
    elements.pdfInput.click();
  });
  elements.errorChooseButton.addEventListener("click", () => {
    elements.pdfInput.click();
  });
  for (const eventName of ["dragenter", "dragover"]) {
    elements.dropZone.addEventListener(eventName, (event) => {
      event.preventDefault();
      elements.dropZone.classList.add("is-dragging");
    });
  }
  for (const eventName of ["dragleave", "drop"]) {
    elements.dropZone.addEventListener(eventName, (event) => {
      event.preventDefault();
      elements.dropZone.classList.remove("is-dragging");
    });
  }
  elements.dropZone.addEventListener("drop", (event) => {
    const [file] = event.dataTransfer.files;
    if (file) void handleFile(file);
  });

  elements.sampleButton.addEventListener("click", () => {
    try {
      const analysis = parseStatement(
        SAMPLE_TEXT,
        "synthetic-axis-sample.pdf",
      );
      showAnalysis(analysis);
    } catch (error) {
      showError(friendlyError(error));
    }
  });

  elements.clearButton.addEventListener("click", () => clearStatement());
  elements.inlineClearButton.addEventListener("click", () => clearStatement());
  elements.errorResetButton.addEventListener("click", () => clearStatement());
  elements.searchInput.addEventListener("input", () => {
    window.clearTimeout(state.searchTimer);
    state.searchTimer = window.setTimeout(renderTransactions, 100);
    armIdleClear();
  });
  elements.categoryFilter.addEventListener("change", () => {
    renderTransactions();
    armIdleClear();
  });
  elements.directionFilter.addEventListener("change", () => {
    renderTransactions();
    armIdleClear();
  });
  elements.transactionBody.addEventListener("change", (event) => {
    const select = event.target.closest("select[data-transaction-id]");
    if (!select || !state.analysis) return;
    const transaction = state.analysis.transactions.find(
      (item) => item.id === select.dataset.transactionId,
    );
    if (!transaction || !CATEGORY_BY_KEY.has(select.value)) return;
    transaction.category = select.value;
    transaction.categoryConfidence = 1;
    transaction.userEdited = true;
    renderCategories();
    renderLargeSpends();
    armIdleClear();
    announce(`Category changed to ${categoryLabel(select.value)}.`);
  });

  elements.passwordForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const password = elements.passwordInput.value;
    if (!password || !state.passwordUpdate) return;
    const updatePassword = state.passwordUpdate;
    state.passwordUpdate = null;
    elements.passwordInput.value = "";
    elements.passwordDialog.close();
    updatePassword(password);
  });
  elements.passwordCancel.addEventListener("click", () => {
    cancelPasswordPrompt();
  });
  elements.passwordDialog.addEventListener("cancel", (event) => {
    event.preventDefault();
    cancelPasswordPrompt();
  });

  document.addEventListener("pointerdown", armIdleClear, { passive: true });
  document.addEventListener("keydown", armIdleClear);
  window.addEventListener("pagehide", () => clearStatement({ announce: false }));
}

async function handleFile(file) {
  clearActiveData();
  if (!file.name.toLowerCase().endsWith(".pdf")) {
    showError("Choose a PDF exported by your bank.");
    return;
  }
  if (file.size > MAX_FILE_BYTES) {
    showError("This PDF is larger than 25 MB. Export a smaller date range.");
    return;
  }

  setProcessing(
    "Reading statement locally…",
    "PDF text extraction is running only inside this browser tab.",
  );
  try {
    const text = await extractPdfText(file);
    setProcessing(
      "Checking balances and categories…",
      "The extracted text remains in browser memory only.",
    );
    await nextFrame();
    const analysis = parseStatement(text, file.name);
    showAnalysis(analysis);
  } catch (error) {
    if (state.userCancelled) {
      state.userCancelled = false;
      clearStatement({ announce: false, restoreFocus: true });
      return;
    }
    showError(friendlyError(error));
  }
}

async function extractPdfText(file) {
  const buffer = await file.arrayBuffer();
  state.sourceBytes = new Uint8Array(buffer);
  armIdleClear();
  const loadingTask = getDocument({
    data: state.sourceBytes,
    isEvalSupported: false,
  });
  state.loadingTask = loadingTask;
  loadingTask.onPassword = (updatePassword, reason) => {
    openPasswordDialog(updatePassword, reason);
  };

  let pdf;
  try {
    pdf = await loadingTask.promise;
    const pages = [];
    for (let pageNumber = 1; pageNumber <= pdf.numPages; pageNumber += 1) {
      setProcessing(
        "Reading statement locally…",
        `Extracting page ${pageNumber} of ${pdf.numPages}. Nothing is uploaded.`,
      );
      const page = await pdf.getPage(pageNumber);
      pages.push(await extractPageLines(page));
      page.cleanup();
    }
    return pages.flat().join("\n");
  } finally {
    await loadingTask.destroy();
    state.loadingTask = null;
    state.passwordUpdate = null;
    wipeSourceBytes();
  }
}

async function extractPageLines(page) {
  const content = await page.getTextContent({
    disableNormalization: false,
  });
  const rows = [];
  for (const item of content.items) {
    const value = String(item.str ?? "").trim();
    if (!value) continue;
    const x = item.transform?.[4] ?? 0;
    const y = item.transform?.[5] ?? 0;
    let row = rows.find((candidate) => Math.abs(candidate.y - y) <= 2.5);
    if (!row) {
      row = { y, items: [] };
      rows.push(row);
    }
    row.items.push({ x, width: item.width ?? 0, value });
  }

  return rows
    .sort((left, right) => right.y - left.y)
    .map((row) => {
      row.items.sort((left, right) => left.x - right.x);
      let line = "";
      let previousEnd = null;
      for (const item of row.items) {
        if (
          line &&
          previousEnd !== null &&
          item.x - previousEnd > 1.5 &&
          !line.endsWith(" ")
        ) {
          line += " ";
        }
        line += item.value;
        previousEnd = item.x + item.width;
      }
      return line.replace(/\s+/g, " ").trim();
    })
    .filter(Boolean);
}

function openPasswordDialog(updatePassword, reason) {
  state.passwordUpdate = updatePassword;
  elements.passwordMessage.textContent =
    reason === PasswordResponses.INCORRECT_PASSWORD
      ? "That password did not unlock the PDF. Try again."
      : "Enter the PDF password. It is used only in memory and cleared immediately.";
  if (!elements.passwordDialog.open) elements.passwordDialog.showModal();
  elements.passwordInput.value = "";
  window.setTimeout(() => elements.passwordInput.focus(), 0);
}

function parseStatement(text, fileName) {
  const normalizedText = text
    .replace(/\r\n/g, "\n")
    .replace(/\r/g, "\n")
    .replace(/\u00a0/g, " ");
  if (normalizedText.trim().length < 40) {
    throw new Error(
      "No selectable text was found. This may be a scanned statement.",
    );
  }

  const bankDetection = detectBank(normalizedText);
  const opening = firstMoney(
    /^\s*OPENING\s+BALANCE[^\d₹(−\-\r\n]*((?:[-−]\s*)?(?:₹\s*)?\(?[\d,]+\.\d{2}\)?(?:\s*(?:CR|DR))?)/im,
    normalizedText,
    { signedBalance: true },
  );
  const declaredClosing = firstMoney(
    /^\s*CLOSING\s+BALANCE[^\d₹(−\-\r\n]*((?:[-−]\s*)?(?:₹\s*)?\(?[\d,]+\.\d{2}\)?(?:\s*(?:CR|DR))?)/im,
    normalizedText,
    { signedBalance: true },
  );
  const periodMatch = normalizedText.match(
    /FROM\s*:?\s*(\d{2}[-/]\d{2}[-/]\d{4})[\s\S]{0,40}?TO\s*:?\s*(\d{2}[-/]\d{2}[-/]\d{4})/i,
  );
  const warnings = [];
  const candidates = extractCandidates(normalizedText);
  if (!candidates.length) {
    throw new Error(
      "No transaction rows with a date, amount, and balance were found.",
    );
  }
  if (!bankDetection.bank) {
    warnings.push(
      "The bank name was not detected. A generic statement layout was used.",
    );
  }
  if (opening === null) {
    warnings.push(
      "Opening balance was not found, so the first transaction needs review.",
    );
  }
  if (declaredClosing === null) {
    warnings.push(
      "Closing balance was not found in the statement summary.",
    );
  }

  const chronological = chronologicalRows(candidates);
  let previousBalance = opening;
  let matchedBalanceSteps = 0;
  const transactions = [];
  chronological.forEach((row, index) => {
    const inferred = inferTransaction(row, previousBalance);
    const payee = extractPayee(row.description);
    const category = categorize(
      row.description,
      payee,
      inferred.direction,
    );
    const id = `${row.date.getTime()}-${index}`;
    if (inferred.balanceMatched) {
      matchedBalanceSteps += 1;
    } else {
      warnings.push(
        `Could not match ${formatCurrency(inferred.amountPaise)} to the balance sequence.`,
      );
    }
    transactions.push({
      id,
      date: row.date,
      description: row.description,
      payee,
      amountPaise: inferred.amountPaise,
      direction: inferred.direction,
      balancePaise: row.balancePaise,
      category: category.key,
      categoryConfidence: category.confidence,
      userEdited: false,
    });
    previousBalance = row.balancePaise;
  });

  const totalDebitsPaise = transactions
    .filter((item) => item.direction === "debit")
    .reduce((sum, item) => sum + item.amountPaise, 0);
  const totalCreditsPaise = transactions
    .filter((item) => item.direction === "credit")
    .reduce((sum, item) => sum + item.amountPaise, 0);
  const lastBalance = transactions.at(-1)?.balancePaise ?? null;
  const closingBalancePaise = declaredClosing ?? lastBalance;
  const hasCompleteEquation = opening !== null && declaredClosing !== null;
  const equationMatches =
    hasCompleteEquation &&
    opening + totalCreditsPaise - totalDebitsPaise === declaredClosing;
  const totalsStatus = declaredTotalsStatus(
    normalizedText,
    totalDebitsPaise,
    totalCreditsPaise,
  );
  if (hasCompleteEquation && !equationMatches) {
    warnings.push(
      "The opening balance, credits, debits, and closing balance do not reconcile.",
    );
  }
  if (totalsStatus === "mismatched") {
    warnings.push(
      "The extracted debit and credit totals do not match the statement summary.",
    );
  } else if (totalsStatus === "malformed") {
    warnings.push("The statement total line could not be read completely.");
  } else if (totalsStatus === "unordered") {
    warnings.push(
      "The debit and credit order of the statement total columns could not be determined.",
    );
  }
  if (transactions.length < 2) {
    warnings.push(
      "Only one transaction was found. Confirm that every statement page was included.",
    );
  }

  const matchRatio = matchedBalanceSteps / Math.max(1, transactions.length);
  const reconciliationVerified =
    hasCompleteEquation &&
    equationMatches &&
    !["mismatched", "malformed", "unordered"].includes(totalsStatus);
  const confidence = Math.min(
    1,
    bankDetection.confidence * 0.2 +
      matchRatio * 0.6 +
      (reconciliationVerified ? 0.2 : 0),
  );
  const quality =
    transactions.length < 2 || confidence < 0.45
      ? "incomplete"
      : !reconciliationVerified ||
          !bankDetection.bank ||
          matchedBalanceSteps !== transactions.length
        ? "needsReview"
        : "verified";

  const accountMatch = normalizedText.match(
    /(?:ACCOUNT|A\/C)(?:\s+NO\.?)?[^A-Z0-9X*]*([X*]*\d{4}|\d{6,18})\b/i,
  );
  const accountDigits = accountMatch?.[1]?.replace(/\D/g, "") ?? "";
  const dates = transactions.map((item) => item.date.getTime());
  const periodStart = periodMatch
    ? parseDate(periodMatch[1])
    : new Date(Math.min(...dates));
  const periodEnd = periodMatch
    ? parseDate(periodMatch[2])
    : new Date(Math.max(...dates));

  return {
    fileName,
    bank: bankDetection.bank,
    accountHint:
      accountDigits.length >= 4 ? `•••• ${accountDigits.slice(-4)}` : null,
    periodStart,
    periodEnd,
    openingBalancePaise: opening,
    closingBalancePaise,
    totalDebitsPaise,
    totalCreditsPaise,
    quality,
    confidence,
    warnings,
    transactions: transactions.reverse(),
  };
}

function extractCandidates(text) {
  const result = [];
  const pending = [];
  let partial = null;
  let insideTransactions = false;

  for (const rawLine of text.split("\n")) {
    const line = rawLine.replace(/\s+/g, " ").trim();
    if (!line) continue;
    const upper = line.toUpperCase();

    if (isTransactionHeader(upper)) {
      insideTransactions = true;
      pending.length = 0;
      continue;
    }
    if (isFooter(upper)) {
      partial = null;
      pending.length = 0;
      insideTransactions = false;
      continue;
    }
    if (upper.startsWith("OPENING BALANCE")) {
      insideTransactions = true;
      pending.length = 0;
      continue;
    }

    const dateMatch = line.match(DATE_AT_START);
    if (dateMatch) {
      if (partial) {
        const completed = candidateFrom(partial.date, partial.content);
        if (completed) result.push(completed);
        partial = null;
      }
      const date = parseDate(dateMatch[1]);
      if (!date) continue;
      const rest = dateMatch[2].trim();
      const parts = [];
      if (insideTransactions && pending.length) parts.push(...pending);
      if (rest) parts.push(rest);
      const combined = parts.join(" ");
      pending.length = 0;
      const candidate = candidateFrom(date, combined);
      if (candidate) {
        result.push(candidate);
      } else {
        partial = { date, content: combined };
      }
      insideTransactions = true;
      continue;
    }

    if (partial) {
      partial.content += ` ${line}`;
      const candidate = candidateFrom(partial.date, partial.content);
      if (candidate) {
        result.push(candidate);
        partial = null;
      }
      continue;
    }

    if (insideTransactions && !isNoise(upper)) {
      pending.push(line);
      if (pending.length > 4) pending.shift();
    }
  }

  if (partial) {
    const candidate = candidateFrom(partial.date, partial.content);
    if (candidate) result.push(candidate);
  }
  return result;
}

function candidateFrom(date, content) {
  const matches = moneyMatches(content);
  if (matches.length < 2) return null;
  const amountValues = matches
    .slice(0, -1)
    .map((match) => parsePaise(match[0]))
    .filter((value) => value !== null);
  const balancePaise = parsePaise(matches.at(-1)[0], {
    signedBalance: true,
  });
  if (!amountValues.length || balancePaise === null) return null;
  const description = content
    .slice(0, matches[0].index)
    .replace(/\s+/g, " ")
    .trim();
  if (!description || isNoise(description.toUpperCase())) return null;
  return {
    date,
    description,
    amountCandidatesPaise: amountValues,
    balancePaise,
    rawContent: content,
  };
}

function chronologicalRows(rows) {
  const firstDate = rows[0].date.getTime();
  const firstDistinct = rows.find((item) => item.date.getTime() !== firstDate);
  if (firstDistinct && firstDistinct.date.getTime() < firstDate) {
    return [...rows].reverse();
  }
  return rows;
}

function inferTransaction(row, previousBalance) {
  if (previousBalance !== null) {
    const delta = row.balancePaise - previousBalance;
    if (delta !== 0) {
      const amountPaise = Math.abs(delta);
      return {
        amountPaise,
        direction: delta > 0 ? "credit" : "debit",
        balanceMatched: row.amountCandidatesPaise.some(
          (candidate) => Math.abs(candidate - amountPaise) <= 1,
        ),
      };
    }
  }
  return {
    amountPaise:
      row.amountCandidatesPaise.find((candidate) => candidate > 0) ?? 0,
    direction: explicitDirection(row.rawContent),
    balanceMatched: previousBalance === null,
  };
}

function explicitDirection(value) {
  const upper = value.toUpperCase();
  return /\bCR\b/.test(upper) ||
    ["SALARY", "INTEREST PAID", "REFUND", "REVERSAL", "PUR REV", "CASH DEPOSIT"].some(
      (keyword) => upper.includes(keyword),
    )
    ? "credit"
    : "debit";
}

function declaredTotalsStatus(text, debits, credits) {
  const line = text.match(/^\s*TRANSACTION\s+TOTAL[^\r\n]*$/im)?.[0];
  if (!line) return "unavailable";
  const values = moneyMatches(line)
    .map((match) => parsePaise(match[0]))
    .filter((value) => value !== null);
  if (values.length < 2) return "malformed";
  const [first, second] = values.slice(-2);
  const order = detectTotalColumnOrder(text);
  if (!order) return "unordered";
  const expected =
    order === "debit-credit" ? [debits, credits] : [credits, debits];
  return first === expected[0] && second === expected[1]
    ? "matched"
    : "mismatched";
}

function detectTotalColumnOrder(text) {
  for (const line of text.split("\n")) {
    const upper = line.toUpperCase();
    if (!upper.includes("BALANCE")) continue;
    const debitIndexes = ["DEBIT", "WITHDRAWAL", "WITHDRAWALS"]
      .map((token) => upper.indexOf(token))
      .filter((index) => index >= 0);
    const creditIndexes = ["CREDIT", "DEPOSIT", "DEPOSITS"]
      .map((token) => upper.indexOf(token))
      .filter((index) => index >= 0);
    if (!debitIndexes.length || !creditIndexes.length) continue;
    return Math.min(...debitIndexes) < Math.min(...creditIndexes)
      ? "debit-credit"
      : "credit-debit";
  }
  return null;
}

function detectBank(text) {
  const sample = text.slice(0, 16000);
  const normalized = normalizeText(sample);
  let bestBank = null;
  let bestScore = 0;

  for (const bank of bankRegistry) {
    let score = 0;
    const terms = new Set([
      bank.name,
      stripBankSuffix(bank.name),
      ...(bank.aliases ?? []),
    ]);
    for (const term of terms) {
      const normalizedTerm = normalizeText(term);
      if (!normalizedTerm) continue;
      const isShortExact =
        normalizedTerm.length === 3 &&
        new RegExp(`(?:^|\\s)${escapeRegex(normalizedTerm)}(?:$|\\s)`).test(
          normalized,
        );
      if (normalizedTerm.length < 4 && !isShortExact) continue;
      if (normalized.includes(normalizedTerm)) {
        score = Math.max(score, normalizedTerm.length >= 16 ? 0.72 : 0.5);
      }
    }
    for (const prefix of bank.ifscPrefixes ?? []) {
      if (
        new RegExp(
          `\\b${escapeRegex(prefix)}0[A-Z0-9]{6}\\b`,
          "i",
        ).test(sample)
      ) {
        score = Math.max(score, 0.96);
      }
    }
    if (score > bestScore) {
      bestScore = score;
      bestBank = bank;
    }
  }
  return bestScore >= 0.45
    ? { bank: bestBank, confidence: bestScore }
    : { bank: null, confidence: 0 };
}

function categorize(description, payee, direction) {
  const text = `${description} ${payee}`.toUpperCase();
  if (direction === "credit") {
    if (containsAny(text, ["SALARY", "PAYROLL", "WAGES"])) {
      return { key: "income", confidence: 0.98 };
    }
    if (containsAny(text, ["INT.PD", "INTEREST PAID", "INTEREST CREDIT"])) {
      return { key: "interest", confidence: 0.98 };
    }
    if (
      containsAny(text, ["REFUND", "REVERSAL", "REV TXN", "PUR REV", "CASHBACK"])
    ) {
      return { key: "refund", confidence: 0.95 };
    }
    return { key: "income", confidence: 0.58 };
  }

  for (const [key, keywords] of debitRules) {
    if (containsAny(text, keywords)) return { key, confidence: 0.9 };
  }
  if (
    containsAny(text, [
      "UPI/P2A",
      "IMPS/P2A",
      "NEFT",
      "RTGS",
      "FUND TRANSFER",
    ])
  ) {
    return { key: "transfers", confidence: 0.78 };
  }
  return { key: "other", confidence: 0.42 };
}

function extractPayee(description) {
  const upi = description.match(/\/P2[AM]\/\d+\/([^/]+?)(?:\/|$)/i);
  if (upi) return cleanPayee(upi[1]);
  const transfer = description.match(
    /(?:NEFT|IMPS|RTGS)\/[^/]+\/([^/]+?)(?:\/|$)/i,
  );
  if (transfer) return cleanPayee(transfer[1]);
  const pos = description.match(/(?:POS|ECOM)\/([^/]+?)(?:\/|$)/i);
  if (pos) return cleanPayee(pos[1]);
  return cleanPayee(
    description.replace(/\b\d{10,}\b/g, "").replace(/\s+/g, " ").trim(),
  );
}

function cleanPayee(value) {
  const cleaned = value
    .replace(/\b(?:PAYMENT|PAYMEN|PAY TO)\b.*$/i, "")
    .replace(/\s+/g, " ")
    .trim();
  return cleaned.length <= 72 ? cleaned : `${cleaned.slice(0, 69).trim()}…`;
}

function containsAny(text, keywords) {
  return keywords.some((keyword) => {
    const tokens = keyword
      .trim()
      .split(/\s+/)
      .map(escapeRegex)
      .join("\\s+");
    return new RegExp(`(?:^|[^A-Z0-9])${tokens}(?=$|[^A-Z0-9])`, "i").test(
      text,
    );
  });
}

function parseDate(value) {
  const normalized = value.trim().toUpperCase();
  let match = normalized.match(/^(\d{2})[-/](\d{2})[-/](\d{2}|\d{4})$/);
  if (match) {
    const year = match[3].length === 2 ? 2000 + Number(match[3]) : Number(match[3]);
    return validDate(year, Number(match[2]), Number(match[1]));
  }
  match = normalized.match(
    /^(\d{2})[-\s](JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC)[-\s](\d{2}|\d{4})$/,
  );
  if (match) {
    const month =
      ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"].indexOf(
        match[2],
      ) + 1;
    const year = match[3].length === 2 ? 2000 + Number(match[3]) : Number(match[3]);
    return validDate(year, month, Number(match[1]));
  }
  match = normalized.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (match) return validDate(Number(match[1]), Number(match[2]), Number(match[3]));
  return null;
}

function validDate(year, month, day) {
  const date = new Date(year, month - 1, day);
  return date.getFullYear() === year &&
    date.getMonth() === month - 1 &&
    date.getDate() === day
    ? date
    : null;
}

function parsePaise(value, { signedBalance = false } = {}) {
  const suffix = value.trim().match(/\b(DR|CR)$/i)?.[1]?.toUpperCase();
  const leadingNegative = /^\s*[-−]/.test(value);
  const negative =
    (value.includes("(") && value.includes(")")) ||
    leadingNegative ||
    (signedBalance && suffix === "DR");
  const numeric = value
    .replace(/[₹,\s()−-]/g, "")
    .replace(/(?:CR|DR)$/i, "");
  const amount = Number.parseFloat(numeric);
  if (!Number.isFinite(amount)) return null;
  const paise = Math.round(amount * 100);
  return signedBalance && negative ? -paise : paise;
}

function firstMoney(pattern, text, options) {
  const match = text.match(pattern);
  return match ? parsePaise(match[1], options) : null;
}

function moneyMatches(value) {
  return [...value.matchAll(new RegExp(MONEY_SOURCE, "gi"))];
}

function isTransactionHeader(upper) {
  return (
    (upper.includes("TRAN DATE") ||
      upper.includes("TXN DATE") ||
      upper.includes("TRANSACTION DATE") ||
      upper.startsWith("DATE ")) &&
    (upper.includes("BALANCE") ||
      upper.includes("DEBIT") ||
      upper.includes("WITHDRAWAL"))
  );
}

function isFooter(upper) {
  return (
    upper.startsWith("TRANSACTION TOTAL") ||
    upper.startsWith("CLOSING BALANCE") ||
    upper.includes("END OF STATEMENT") ||
    upper.startsWith("LEGENDS :") ||
    upper.startsWith("UNLESS THE CONSTITUENT")
  );
}

function isNoise(upper) {
  return (
    upper.startsWith("PAGE ") ||
    upper.includes("CUSTOMER ID") ||
    upper.includes("REGISTERED MOBILE") ||
    upper.includes("REGISTERED EMAIL") ||
    upper.includes("IFSC CODE") ||
    upper.includes("MICR CODE") ||
    upper.includes("NOMINEE REGISTERED") ||
    upper.includes("BRANCH ADDRESS") ||
    upper.includes("CURRENCY:")
  );
}

function showAnalysis(analysis) {
  state.analysis = analysis;
  renderDashboard();
  setView("dashboard");
  elements.clearButton.hidden = false;
  armIdleClear();
  window.scrollTo({ top: 0, behavior: "instant" });
  window.setTimeout(() => {
    elements.analysisBank.focus({ preventScroll: true });
  }, 0);
  announce(
    `${analysis.transactions.length} transactions analyzed. Status: ${qualityLabel(analysis.quality)}.`,
  );
}

function renderDashboard() {
  const analysis = state.analysis;
  if (!analysis) return;
  const bankName = analysis.bank?.name ?? "Bank not detected";
  elements.analysisFile.textContent = analysis.fileName;
  elements.analysisBank.textContent = bankName;
  const meta = [
    formatPeriod(analysis.periodStart, analysis.periodEnd),
    analysis.accountHint,
    `${analysis.transactions.length} transactions`,
  ].filter(Boolean);
  elements.analysisPeriod.textContent = meta.join(" · ");
  elements.qualityBadge.textContent = qualityLabel(analysis.quality);
  elements.qualityBadge.className = `quality-badge ${qualityClass(analysis.quality)}`;
  elements.metricSpent.textContent = formatCurrency(analysis.totalDebitsPaise);
  elements.metricReceived.textContent = formatCurrency(
    analysis.totalCreditsPaise,
  );
  elements.metricOpening.textContent =
    analysis.openingBalancePaise === null
      ? "Not found"
      : formatCurrency(analysis.openingBalancePaise);
  elements.metricClosing.textContent =
    analysis.closingBalancePaise === null
      ? "Not found"
      : formatCurrency(analysis.closingBalancePaise);
  renderWarnings();
  renderCategories();
  renderDailyChart();
  renderLargeSpends();
  renderTransactions();
}

function renderWarnings() {
  const analysis = state.analysis;
  elements.warningList.replaceChildren();
  if (!analysis?.warnings.length && analysis?.bank?.status !== "revoked") {
    elements.warningList.hidden = true;
    return;
  }
  elements.warningList.hidden = false;
  const title = document.createElement("strong");
  title.textContent = "Review notes";
  const list = document.createElement("ul");
  if (analysis.bank?.status === "revoked" && analysis.bank.statusNote) {
    const item = document.createElement("li");
    item.textContent = analysis.bank.statusNote;
    list.append(item);
  }
  for (const warning of analysis.warnings) {
    const item = document.createElement("li");
    item.textContent = warning;
    list.append(item);
  }
  elements.warningList.append(title, list);
}

function renderCategories() {
  const analysis = state.analysis;
  elements.categoryChart.replaceChildren();
  if (!analysis) return;
  const totals = new Map();
  for (const transaction of analysis.transactions) {
    if (transaction.direction !== "debit") continue;
    totals.set(
      transaction.category,
      (totals.get(transaction.category) ?? 0) + transaction.amountPaise,
    );
  }
  const sorted = [...totals.entries()].sort((a, b) => b[1] - a[1]);
  if (!sorted.length) {
    elements.categoryChart.append(emptyCopy("No debit transactions found."));
    return;
  }
  const maximum = sorted[0][1];
  for (const [key, value] of sorted) {
    const category = CATEGORY_BY_KEY.get(key) ?? CATEGORY_BY_KEY.get("other");
    const row = document.createElement("div");
    row.className = "category-row";
    row.setAttribute(
      "aria-label",
      `${category.label}, ${formatCurrency(value)}`,
    );
    const label = document.createElement("div");
    label.className = "category-label";
    const name = document.createElement("span");
    name.textContent = category.label;
    const amount = document.createElement("span");
    amount.textContent = formatCurrency(value);
    label.append(name, amount);
    const track = document.createElement("div");
    track.className = "category-track";
    const fill = document.createElement("div");
    fill.className = "category-fill";
    fill.style.width = `${Math.max(1.5, (value / maximum) * 100)}%`;
    fill.style.setProperty("--category-color", category.color);
    track.append(fill);
    row.append(label, track);
    elements.categoryChart.append(row);
  }
}

function renderDailyChart() {
  const analysis = state.analysis;
  elements.dailyChart.replaceChildren();
  if (!analysis) return;
  const totals = new Map();
  for (const transaction of analysis.transactions) {
    if (transaction.direction !== "debit") continue;
    const day = new Date(
      transaction.date.getFullYear(),
      transaction.date.getMonth(),
      transaction.date.getDate(),
    );
    const key = day.getTime();
    totals.set(key, (totals.get(key) ?? 0) + transaction.amountPaise);
  }
  const daily = [...totals.entries()]
    .map(([timestamp, amount]) => ({ date: new Date(timestamp), amount }))
    .sort((a, b) => a.date - b.date);
  const total = daily.reduce((sum, item) => sum + item.amount, 0);
  elements.dailySummary.textContent = daily.length
    ? `${daily.length} active days · ${formatCurrency(total)}`
    : "No debit activity";
  if (!daily.length) {
    elements.dailyChart.append(emptyCopy("No debit transactions found."));
    return;
  }

  const namespace = "http://www.w3.org/2000/svg";
  const width = Math.max(520, daily.length * 22);
  const height = 230;
  const baseline = 188;
  const maximum = Math.max(...daily.map((item) => item.amount));
  const svg = document.createElementNS(namespace, "svg");
  svg.setAttribute("viewBox", `0 0 ${width} ${height}`);
  svg.setAttribute("role", "img");
  svg.setAttribute(
    "aria-label",
    `Daily spend. ${daily
      .map(
        (item) =>
          `${dateFormatter.format(item.date)} ${formatCurrency(item.amount)}`,
      )
      .join(", ")}`,
  );
  svg.style.minWidth = `${width}px`;
  const title = document.createElementNS(namespace, "title");
  title.textContent = "Daily spend";
  svg.append(title);
  const gap = width / daily.length;
  const barWidth = Math.max(8, Math.min(16, gap * 0.58));
  const labelInterval = Math.max(1, Math.ceil(daily.length / 6));

  daily.forEach((item, index) => {
    const barHeight = Math.max(3, (item.amount / maximum) * 152);
    const x = gap * index + (gap - barWidth) / 2;
    const rect = document.createElementNS(namespace, "rect");
    rect.setAttribute("x", String(x));
    rect.setAttribute("y", String(baseline - barHeight));
    rect.setAttribute("width", String(barWidth));
    rect.setAttribute("height", String(barHeight));
    rect.setAttribute("rx", "3");
    rect.setAttribute("fill", "var(--primary)");
    const barTitle = document.createElementNS(namespace, "title");
    barTitle.textContent = `${dateFormatter.format(item.date)}: ${formatCurrency(item.amount)}`;
    rect.append(barTitle);
    svg.append(rect);
    if (index % labelInterval === 0 || index === daily.length - 1) {
      const label = document.createElementNS(namespace, "text");
      label.setAttribute("x", String(gap * index + gap / 2));
      label.setAttribute("y", "216");
      label.setAttribute("text-anchor", "middle");
      label.setAttribute("fill", "var(--muted)");
      label.setAttribute("font-size", "11");
      label.textContent = shortDateFormatter.format(item.date);
      svg.append(label);
    }
  });
  elements.dailyChart.append(svg);
}

function renderLargeSpends() {
  const analysis = state.analysis;
  elements.largeSpends.replaceChildren();
  if (!analysis) return;
  const large = analysis.transactions
    .filter(
      (item) =>
        item.direction === "debit" &&
        item.amountPaise >= LARGE_SPEND_PAISE,
    )
    .sort((a, b) => b.amountPaise - a.amountPaise)
    .slice(0, 12);
  if (!large.length) {
    elements.largeSpends.append(
      emptyCopy("No transactions crossed this threshold."),
    );
    return;
  }
  for (const transaction of large) {
    const row = document.createElement("div");
    row.className = "large-row";
    const detail = document.createElement("div");
    const payee = document.createElement("strong");
    payee.textContent = transaction.payee;
    const meta = document.createElement("span");
    meta.textContent = `${dateFormatter.format(transaction.date)} · ${categoryLabel(transaction.category)}`;
    detail.append(payee, meta);
    const amount = document.createElement("strong");
    amount.className = "large-amount";
    amount.textContent = formatCurrency(transaction.amountPaise);
    row.append(detail, amount);
    elements.largeSpends.append(row);
  }
}

function renderTransactions() {
  const analysis = state.analysis;
  elements.transactionBody.replaceChildren();
  if (!analysis) return;
  const query = elements.searchInput.value.trim().toLowerCase();
  const category = elements.categoryFilter.value;
  const direction = elements.directionFilter.value;
  const filtered = analysis.transactions.filter((transaction) => {
    const matchesText =
      !query ||
      transaction.payee.toLowerCase().includes(query) ||
      transaction.description.toLowerCase().includes(query);
    const matchesCategory =
      category === "all" || transaction.category === category;
    const matchesDirection =
      direction === "all" || transaction.direction === direction;
    return matchesText && matchesCategory && matchesDirection;
  });
  const visible = filtered.slice(0, MAX_RENDERED_TRANSACTIONS);
  elements.transactionCount.textContent =
    filtered.length > visible.length
      ? `${filtered.length} matching · showing first ${visible.length}`
      : `${filtered.length} shown`;
  elements.noResults.hidden = filtered.length !== 0;

  for (const transaction of visible) {
    const row = document.createElement("tr");
    row.append(
      tableCell(dateFormatter.format(transaction.date), "Date"),
      tableCell(transaction.payee, "Payee", "payee-cell"),
      categoryCell(transaction),
      tableCell(
        transaction.direction === "debit" ? "Debit" : "Credit",
        "Direction",
        transaction.direction === "credit" ? "direction-credit" : "",
      ),
      tableCell(
        formatCurrency(transaction.amountPaise),
        "Amount",
        "numeric",
      ),
      tableCell(
        formatCurrency(transaction.balancePaise),
        "Balance",
        "numeric",
      ),
    );
    elements.transactionBody.append(row);
  }
}

function categoryCell(transaction) {
  const cell = document.createElement("td");
  cell.dataset.label = "Category";
  cell.setAttribute("aria-label", "Category");
  const select = document.createElement("select");
  select.className = "category-select";
  select.dataset.transactionId = transaction.id;
  select.setAttribute(
    "aria-label",
    `Category for ${transaction.payee}`,
  );
  for (const category of CATEGORY_DEFINITIONS) {
    const option = document.createElement("option");
    option.value = category.key;
    option.textContent = category.label;
    option.selected = category.key === transaction.category;
    select.append(option);
  }
  cell.append(select);
  return cell;
}

function tableCell(value, label, className = "") {
  const cell = document.createElement("td");
  cell.dataset.label = label;
  cell.setAttribute("aria-label", `${label}: ${value}`);
  if (className) cell.className = className;
  cell.textContent = value;
  return cell;
}

function populateCategoryFilter() {
  elements.categoryFilter.replaceChildren();
  const all = document.createElement("option");
  all.value = "all";
  all.textContent = "All categories";
  elements.categoryFilter.append(all);
  for (const category of CATEGORY_DEFINITIONS) {
    const option = document.createElement("option");
    option.value = category.key;
    option.textContent = category.label;
    elements.categoryFilter.append(option);
  }
}

function clearStatement({
  announce: shouldAnnounce = true,
  restoreFocus = shouldAnnounce,
} = {}) {
  window.clearTimeout(state.idleTimer);
  window.clearTimeout(state.searchTimer);
  if (state.loadingTask) state.userCancelled = true;
  void state.loadingTask?.destroy();
  state.loadingTask = null;
  state.passwordUpdate = null;
  if (elements.passwordDialog.open) elements.passwordDialog.close();
  elements.passwordInput.value = "";
  clearActiveData();
  elements.pdfInput.value = "";
  elements.searchInput.value = "";
  elements.categoryFilter.value = "all";
  elements.directionFilter.value = "all";
  elements.clearButton.hidden = true;
  elements.transactionBody.replaceChildren();
  setView("start");
  if (shouldAnnounce) announce("Statement data cleared from this tab.");
  if (restoreFocus) {
    window.setTimeout(() => elements.choosePdfButton.focus(), 0);
  }
  window.scrollTo({ top: 0, behavior: "instant" });
}

function clearActiveData() {
  wipeSourceBytes();
  const analysis = state.analysis;
  if (analysis) {
    for (const transaction of analysis.transactions) {
      transaction.description = "";
      transaction.payee = "";
      transaction.amountPaise = 0;
      transaction.balancePaise = 0;
    }
    analysis.transactions.length = 0;
    analysis.warnings.length = 0;
    analysis.fileName = "";
    analysis.accountHint = null;
  }
  state.analysis = null;
  clearRenderedAnalysis();
}

function clearRenderedAnalysis() {
  for (const element of [
    elements.analysisFile,
    elements.analysisBank,
    elements.analysisPeriod,
    elements.qualityBadge,
    elements.metricSpent,
    elements.metricReceived,
    elements.metricOpening,
    elements.metricClosing,
    elements.dailySummary,
    elements.transactionCount,
  ]) {
    element.textContent = "";
  }
  elements.qualityBadge.className = "quality-badge";
  elements.warningList.replaceChildren();
  elements.warningList.hidden = true;
  elements.categoryChart.replaceChildren();
  elements.dailyChart.replaceChildren();
  elements.largeSpends.replaceChildren();
  elements.transactionBody.replaceChildren();
  elements.noResults.hidden = true;
  elements.autoClearStatus.textContent =
    "Auto-clears after 15 minutes of inactivity.";
}

function wipeSourceBytes() {
  if (state.sourceBytes?.byteLength) state.sourceBytes.fill(0);
  state.sourceBytes = null;
}

function armIdleClear() {
  if (!state.analysis && !state.sourceBytes && !state.loadingTask) return;
  window.clearTimeout(state.idleTimer);
  state.idleTimer = window.setTimeout(() => {
    clearStatement({ announce: false, restoreFocus: true });
    announce("Statement data auto-cleared after 15 minutes of inactivity.");
  }, IDLE_CLEAR_MS);
}

function cancelPasswordPrompt() {
  state.userCancelled = true;
  state.passwordUpdate = null;
  elements.passwordInput.value = "";
  if (elements.passwordDialog.open) elements.passwordDialog.close();
  void state.loadingTask?.destroy();
}

function setProcessing(title, detail) {
  elements.processingTitle.textContent = title;
  elements.processingDetail.textContent = detail;
  setView("processing");
  elements.clearButton.hidden = true;
}

function showError(message) {
  wipeSourceBytes();
  state.loadingTask = null;
  state.passwordUpdate = null;
  elements.errorMessage.textContent = message;
  elements.clearButton.hidden = true;
  setView("error");
  announce(message);
}

function setView(view) {
  elements.startView.hidden = view !== "start";
  elements.processingView.hidden = view !== "processing";
  elements.errorView.hidden = view !== "error";
  elements.dashboardView.hidden = view !== "dashboard";
}

function friendlyError(error) {
  const name = String(error?.name ?? "");
  const message = String(error?.message ?? "");
  if (name.includes("Password") || message.toLowerCase().includes("password")) {
    return "The PDF could not be unlocked with that password.";
  }
  if (
    name.includes("InvalidPDF") ||
    message.toLowerCase().includes("invalid pdf")
  ) {
    return "This file is not a valid readable PDF.";
  }
  if (message) return message;
  return "The PDF could not be read. Export a text-based statement from your bank.";
}

function qualityLabel(quality) {
  if (quality === "verified") return "Verified";
  if (quality === "needsReview") return "Needs review";
  return "Incomplete";
}

function qualityClass(quality) {
  if (quality === "verified") return "quality-verified";
  if (quality === "needsReview") return "quality-review";
  return "quality-incomplete";
}

function categoryLabel(key) {
  return CATEGORY_BY_KEY.get(key)?.label ?? "Other";
}

function formatCurrency(paise) {
  return currencyFormatter.format((paise ?? 0) / 100);
}

function formatPeriod(start, end) {
  if (!start || !end) return "Statement period not found";
  return `${dateFormatter.format(start)} – ${dateFormatter.format(end)}`;
}

function normalizeText(value) {
  return String(value)
    .toUpperCase()
    .replaceAll("&", " AND ")
    .replace(/[^A-Z0-9]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function stripBankSuffix(value) {
  return value
    .replace(/\b(?:LIMITED|LTD)\.?\b/gi, "")
    .replace(/\s+/g, " ")
    .trim();
}

function escapeRegex(value) {
  return String(value).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function emptyCopy(message) {
  const paragraph = document.createElement("p");
  paragraph.className = "empty-copy";
  paragraph.textContent = message;
  return paragraph;
}

function announce(message) {
  elements.liveRegion.textContent = "";
  window.setTimeout(() => {
    elements.liveRegion.textContent = message;
  }, 20);
}

function nextFrame() {
  return new Promise((resolve) => requestAnimationFrame(() => resolve()));
}

export {
  bankRegistryMetadata,
  clearStatement,
  parseStatement,
};

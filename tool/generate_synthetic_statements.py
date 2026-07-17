from pathlib import Path

from reportlab.lib.pagesizes import A4
from reportlab.lib.pdfencrypt import StandardEncryption
from reportlab.pdfgen import canvas


LINES = [
    "AXIS BANK LTD",
    "Statement of Axis Account No: XXXXX4321",
    "IFSC Code: UTIB0001234",
    "Statement period (From: 01-07-2026 To: 07-07-2026)",
    "Tran Date Chq No Particulars Debit Credit Balance Init. Br",
    "OPENING BALANCE 100000.00",
    "NEFT/BANKREF100/ACME SOFTWARE PVT LTD/BANK/SALARY",
    "01-07-2026 SALARY FOR JUL 2026 25000.00 125000.00 100",
    "UPI/P2M/100000000001/GREEN MART/Payment/BANK",
    "02-07-2026 GROCERIES 1200.00 123800.00 100",
    "UPI/P2M/100000000002/ORBIT FUEL STATION/Payment/BANK",
    "03-07-2026 FUEL 2200.00 121600.00 100",
    "CLG/100001/SUNRISE PROPERTIES/BANK",
    "04-07-2026 RENT 15000.00 106600.00 100",
    "UPI/P2M/100000000003/MEDICARE PHARMACY/Payment/BANK",
    "05-07-2026 MEDICALS 350.00 106250.00 100",
    "UPI/P2M/100000000004/SAMPLE CAFE/Payment/BANK",
    "05-07-2026 FOOD 650.00 105600.00 100",
    "UPI/P2M/100000000005/CITY ELECTRICITY/Payment/BANK",
    "06-07-2026 BILL 1800.00 103800.00 100",
    "IMPS/P2A/100000000006/SAMPLE RECIPIENT/BANK",
    "07-07-2026 TRANSFER 5000.00 98800.00 100",
    "TRANSACTION TOTAL 26200.00 25000.00",
    "CLOSING BALANCE 98800.00",
    "+++ End of Statement ++++",
]


def write_statement(path: Path, encryption: StandardEncryption | None = None) -> None:
    pdf = canvas.Canvas(str(path), pagesize=A4, encrypt=encryption)
    pdf.setTitle("Synthetic SpendLens Axis Statement")
    pdf.setAuthor("SpendLens test fixture")
    text = pdf.beginText(42, A4[1] - 48)
    text.setFont("Helvetica", 8.5)
    text.setLeading(15)
    for line in LINES:
        text.textLine(line)
    pdf.drawText(text)
    pdf.save()


def main() -> None:
    fixture_dir = Path("test/fixtures")
    fixture_dir.mkdir(parents=True, exist_ok=True)
    write_statement(fixture_dir / "synthetic_axis_statement.pdf")
    write_statement(
        fixture_dir / "synthetic_axis_statement_password.pdf",
        StandardEncryption(
            userPassword="spendlens-test",
            ownerPassword="spendlens-owner-test",
            canPrint=0,
            canModify=0,
            canCopy=0,
            canAnnotate=0,
        ),
    )


if __name__ == "__main__":
    main()

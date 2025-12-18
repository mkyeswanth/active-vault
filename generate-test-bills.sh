#!/usr/bin/env bash
set -euo pipefail

echo "=========================================="
echo "📄 GENERATING TEST BILLS"
echo "=========================================="
echo

mkdir -p test_bills
cd test_bills

# 1. Electricity Bill
cat > electricity_bill_dec2024.txt << 'EOF'
ELECTRICITY BILL - DECEMBER 2024

Customer: John Doe
Account Number: ELEC-12345
Service Address: 123 Main Street, Apt 4B

Billing Period: Nov 15, 2024 - Dec 15, 2024
Meter Reading: 1245 kWh

CHARGES:
- Energy Charge: $89.50
- Distribution Charge: $25.00
- Taxes: $11.45
--------------------------
TOTAL AMOUNT DUE: $125.95

DUE DATE: January 5, 2025

Payment Methods:
- Online: www.electriccompany.com
- Phone: 1-800-POWER-99
- Mail: PO Box 9999, City, State 12345

LATE FEE: $15.00 after due date
EOF

# 2. Water Bill
cat > water_bill_dec2024.txt << 'EOF'
WATER & SEWAGE BILL - DECEMBER 2024

Account: WATER-67890
Customer: John Doe
Property: 123 Main Street, Apt 4B

Billing Cycle: Nov 1 - Nov 30, 2024
Water Usage: 3,500 gallons

CHARGES:
- Water Service: $45.00
- Sewage Treatment: $38.00
- Environmental Fee: $5.50
--------------------------
TOTAL DUE: $88.50

DUE DATE: December 28, 2024

Pay online at: www.citywater.gov
Customer Service: (555) 123-4567
EOF

# 3. Internet Bill
cat > internet_bill_dec2024.txt << 'EOF'
INTERNET SERVICE BILL - DECEMBER 2024

Provider: FastNet Communications
Account #: INET-99887
Customer: John Doe

Service Plan: Premium Fiber 500 Mbps
Billing Period: Dec 1 - Dec 31, 2024

CHARGES:
- Monthly Service: $79.99
- Equipment Rental: $10.00
- Taxes & Fees: $7.20
--------------------------
TOTAL: $97.19

DUE DATE: December 20, 2024
AUTOPAY: Enabled (Credit Card ending in 4567)

Questions? Call 1-888-FAST-NET
EOF

# 4. Phone Bill
cat > phone_bill_nov2024.txt << 'EOF'
MOBILE PHONE BILL - NOVEMBER 2024

Carrier: MobileLink Wireless
Account: PHONE-54321
Primary Line: (555) 987-6543

Plan: Unlimited Talk, Text & Data
Billing Date: Nov 15 - Dec 14, 2024

CHARGES:
- Line 1 (Primary): $65.00
- Line 2 (Family): $45.00
- Device Payment: $30.00
- Taxes: $14.00
--------------------------
TOTAL DUE: $154.00

DUE DATE: December 14, 2024

Data Usage: 35 GB / Unlimited
International Calls: $0.00
EOF

# 5. Credit Card Bill
cat > creditcard_statement_nov2024.txt << 'EOF'
CREDIT CARD STATEMENT - NOVEMBER 2024

Card: Platinum Rewards Card
Account: XXXX-XXXX-XXXX-8901
Cardholder: John Doe

Statement Period: Oct 15 - Nov 14, 2024
Payment Due Date: December 10, 2024

ACCOUNT SUMMARY:
Previous Balance: $1,234.56
Payments/Credits: -$1,234.56
New Purchases: $856.42
--------------------------
NEW BALANCE: $856.42
MINIMUM PAYMENT DUE: $35.00

RECENT TRANSACTIONS:
Nov 3  - Amazon.com          $123.45
Nov 5  - Shell Gas Station   $45.00
Nov 8  - Grocery Store       $167.89
Nov 12 - Netflix             $15.99
Nov 14 - Restaurant          $78.50

APR: 18.99%
Available Credit: $4,143.58
Credit Limit: $5,000.00
EOF

# 6. Gas Bill
cat > gas_bill_dec2024.txt << 'EOF'
NATURAL GAS BILL - DECEMBER 2024

Provider: City Gas Company
Account Number: GAS-44556
Service Address: 123 Main Street, Apt 4B

Billing Period: Nov 10 - Dec 10, 2024
Gas Usage: 45 therms

CHARGES:
- Gas Supply: $67.50
- Delivery Charge: $28.00
- Customer Charge: $12.00
- Taxes: $10.75
--------------------------
TOTAL AMOUNT: $118.25

DUE DATE: January 8, 2025

Winter Heating Season Notice:
Budget billing available - call (555) GAS-HEAT

LATE PAYMENT: Additional $20 fee after due date
EOF

# 7. Insurance Bill
cat > insurance_premium_dec2024.txt << 'EOF'
AUTO INSURANCE PREMIUM - DECEMBER 2024

Policy Number: AUTO-78945
Insured: John Doe
Vehicle: 2020 Honda Accord
Policy Period: Dec 2024 - Mar 2025 (3 months)

COVERAGE:
- Liability Coverage: $175.00
- Collision Coverage: $95.00
- Comprehensive: $65.00
- Uninsured Motorist: $35.00
--------------------------
QUARTERLY PREMIUM: $370.00

DUE DATE: December 1, 2024

Payment Status: PAID (Nov 28, 2024)
Next Premium Due: March 1, 2025

Questions? Call: 1-800-INSURE-ME
Agent: Sarah Johnson (555) 234-5678
EOF

# 8. Rent Receipt (not a bill, but good for testing)
cat > rent_receipt_dec2024.txt << 'EOF'
RENT RECEIPT - DECEMBER 2024

Landlord: Property Management LLC
Property: 123 Main Street, Apt 4B
Tenant: John Doe

Rent Period: December 1-31, 2024
Monthly Rent: $1,500.00

PAYMENT DETAILS:
Amount Paid: $1,500.00
Payment Date: November 30, 2024
Payment Method: Bank Transfer
Reference #: RENT-20241130-001

Status: PAID IN FULL

Next Payment Due: January 1, 2025
Amount: $1,500.00

Landlord Contact: (555) 456-7890
Emergency Maintenance: (555) 456-7899
EOF

cd ..

echo "✅ Generated 8 test bills in test_bills/"
echo
ls -lh test_bills/
echo
echo "Bills created:"
echo "1. electricity_bill_dec2024.txt - \$125.95 due Jan 5"
echo "2. water_bill_dec2024.txt - \$88.50 due Dec 28"
echo "3. internet_bill_dec2024.txt - \$97.19 due Dec 20"
echo "4. phone_bill_nov2024.txt - \$154.00 due Dec 14"
echo "5. creditcard_statement_nov2024.txt - \$856.42 due Dec 10"
echo "6. gas_bill_dec2024.txt - \$118.25 due Jan 8"
echo "7. insurance_premium_dec2024.txt - \$370.00 PAID"
echo "8. rent_receipt_dec2024.txt - \$1,500.00 PAID"
echo
echo "=========================================="

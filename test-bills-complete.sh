#!/usr/bin/env bash
set -euo pipefail

echo "=========================================="
echo "🧾 COMPLETE BILL MANAGEMENT TEST"
echo "=========================================="
echo

# Step 1: Generate bills
echo "STEP 1: Generating test bills..."
./generate-test-bills.sh
echo

# Step 2: Upload bills with AI
echo "STEP 2: Uploading bills with AI analysis..."
echo "This will take ~2 minutes (AI processing)..."
./upload-bills-with-ai.sh
echo

# Step 3: Test AI questions
API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

TOKEN=$(curl -s -X POST "$API/api/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$USERNAME\",\"password\":\"$PASSWORD\"}" \
  | jq -r '.access_token')

echo "=========================================="
echo "STEP 3: Testing AI Questions"
echo "=========================================="
echo

# Question 1: Find electricity bill
echo "❓ Question 1: Where is my electricity bill and how much is it?"
echo "---"
ANSWER=$(curl -s -X POST "$API/api/files/ask" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"question": "Where is my electricity bill? How much is the total amount and when is it due?"}')

echo "$ANSWER" | jq -r '.answer'
echo
echo "📎 Related files:"
echo "$ANSWER" | jq -r '.related_files[]? | "  - \(.filename) (\(.category))"'
echo
sleep 2

# Question 2: Internet bill
echo "❓ Question 2: What is my internet bill amount and due date?"
echo "---"
ANSWER=$(curl -s -X POST "$API/api/files/ask" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"question": "What is my internet bill amount and when is the due date?"}')

echo "$ANSWER" | jq -r '.answer'
echo
sleep 2

# Question 3: All bills due in December
echo "❓ Question 3: List all bills due in December 2024"
echo "---"
ANSWER=$(curl -s -X POST "$API/api/files/ask" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"question": "List all bills that are due in December 2024 with their amounts and due dates"}')

echo "$ANSWER" | jq -r '.answer'
echo
sleep 2

# Question 4: Total expenses
echo "❓ Question 4: What are my total monthly expenses?"
echo "---"
ANSWER=$(curl -s -X POST "$API/api/files/ask" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"question": "Calculate my total monthly expenses from all the bills"}')

echo "$ANSWER" | jq -r '.answer'
echo
sleep 2

# Question 5: Specific bill details
echo "❓ Question 5: What is my water bill account number and usage?"
echo "---"
ANSWER=$(curl -s -X POST "$API/api/files/ask" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"question": "What is my water bill account number and how much water did I use?"}')

echo "$ANSWER" | jq -r '.answer'
echo
sleep 2

# Question 6: Payment status
echo "❓ Question 6: Which bills have I already paid?"
echo "---"
ANSWER=$(curl -s -X POST "$API/api/files/ask" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"question": "Which bills have already been paid?"}')

echo "$ANSWER" | jq -r '.answer'
echo

echo "=========================================="
echo "✅ COMPLETE TEST FINISHED"
echo "=========================================="
echo
echo "Your vault now has:"
echo "  • 8 different bills uploaded"
echo "  • AI-generated tags and summaries"
echo "  • Smart Q&A capability"
echo
echo "Try your own questions:"
echo "  ./ask-ai.sh \"What bills are overdue?\""
echo "  ./ask-ai.sh \"Show me my gas bill details\""
echo "  ./ask-ai.sh \"Which bill has the highest amount?\""
echo "=========================================="

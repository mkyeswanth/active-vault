#!/bin/bash

echo "🗄️  Initializing Lavix Vault Database..."

# Run the schema
docker exec -i vault-postgres psql -U vault -d vault < schema.sql

echo "✅ Database initialized!"

# Show tables
echo ""
echo "📋 Created tables:"
docker exec -i vault-postgres psql -U vault -d vault -c "\dt"

echo ""
echo "👁️  Created views:"
docker exec -i vault-postgres psql -U vault -d vault -c "\dv"

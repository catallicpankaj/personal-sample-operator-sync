#!/bin/bash

# Build and Deploy Script
# Exits immediately if any command fails

set -e  # Exit on any error
set -o pipefail  # Exit on pipe failures

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}========================================${NC}"
echo -e "${YELLOW}Starting Build and Deploy Process${NC}"
echo -e "${YELLOW}========================================${NC}"

# Stage 1: Maven Build
echo -e "\n${YELLOW}[Stage 1/4] Running Maven Clean Install...${NC}"
if mvn clean install; then
    echo -e "${GREEN}✓ Maven build completed successfully${NC}"
else
    echo -e "${RED}✗ Maven build failed${NC}"
    exit 1
fi

# Stage 2: Docker Build
echo -e "\n${YELLOW}[Stage 2/4] Building Docker Image...${NC}"
if docker build -t catallicpankaj/personal-sample-operator-sync:latest .; then
    echo -e "${GREEN}✓ Docker build completed successfully${NC}"
else
    echo -e "${RED}✗ Docker build failed${NC}"
    exit 1
fi

# Stage 3: Docker Push
echo -e "\n${YELLOW}[Stage 3/4] Pushing Docker Image...${NC}"
if docker push catallicpankaj/personal-sample-operator-sync:latest; then
    echo -e "${GREEN}✓ Docker push completed successfully${NC}"
else
    echo -e "${RED}✗ Docker push failed${NC}"
    exit 1
fi

# Stage 4: Kubernetes Deployment
echo -e "\n${YELLOW}[Stage 4/4] Deploying to Kubernetes...${NC}"

# Delete existing deployment (ignore errors if it doesn't exist)
echo -e "${YELLOW}Deleting existing deployment...${NC}"
kubectl delete deployment personal-sample-operator-sync -n app 2>/dev/null || echo "No existing deployment found (this is OK)"

# Apply new deployment
echo -e "${YELLOW}Applying new deployment...${NC}"
if kubectl apply -f deployment.yaml -n app; then
    echo -e "${GREEN}✓ Deployment completed successfully${NC}"
else
    echo -e "${RED}✗ Deployment failed${NC}"
    exit 1
fi

# Wait for deployment to be ready
echo -e "\n${YELLOW}Waiting for deployment to be ready...${NC}"
if kubectl wait --for=condition=available --timeout=120s deployment/personal-sample-operator-sync -n app; then
    echo -e "${GREEN}✓ Deployment is ready${NC}"
else
    echo -e "${RED}✗ Deployment timeout or failed${NC}"
    exit 1
fi

echo -e "\n${GREEN}========================================${NC}"
echo -e "${GREEN}Build and Deploy Completed Successfully!${NC}"
echo -e "${GREEN}========================================${NC}"

# Show pod status
echo -e "\n${YELLOW}Current Pod Status:${NC}"
kubectl get pods -n app -l app=personal-sample-operator-sync

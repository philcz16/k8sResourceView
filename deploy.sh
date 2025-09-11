#!/bin/bash

# Kubernetes Metrics Dashboard Deployment Script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
IMAGE_NAME="k8s-metrics-dashboard"
IMAGE_TAG="latest"
REGISTRY=""
NAMESPACE="k8s-metrics-dashboard"
BUILD_IMAGE=false
PUSH_IMAGE=false
DEPLOY=false
PORT_FORWARD=false
DEPLOY_METRICS_SERVER=false

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -b, --build          Build Docker image"
    echo "  -p, --push           Push image to registry (requires --registry)"
    echo "  -d, --deploy         Deploy to Kubernetes"
    echo "  -f, --port-forward   Port forward to access dashboard"
    echo "  -m, --metrics-server Deploy metrics-server (if not already installed)"
    echo "  -r, --registry REG   Docker registry URL"
    echo "  -t, --tag TAG        Image tag (default: latest)"
    echo "  -n, --namespace NS   Kubernetes namespace (default: k8s-metrics-dashboard)"
    echo "  -h, --help           Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 --build --deploy --port-forward"
    echo "  $0 --build --push --registry myregistry.com --deploy"
    echo "  $0 --deploy --port-forward"
    echo "  $0 --metrics-server --deploy --port-forward"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -b|--build)
            BUILD_IMAGE=true
            shift
            ;;
        -p|--push)
            PUSH_IMAGE=true
            shift
            ;;
        -d|--deploy)
            DEPLOY=true
            shift
            ;;
        -f|--port-forward)
            PORT_FORWARD=true
            shift
            ;;
        -m|--metrics-server)
            DEPLOY_METRICS_SERVER=true
            shift
            ;;
        -r|--registry)
            REGISTRY="$2"
            shift 2
            ;;
        -t|--tag)
            IMAGE_TAG="$2"
            shift 2
            ;;
        -n|--namespace)
            NAMESPACE="$2"
            shift 2
            ;;
        -h|--help)
            show_usage
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
done

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    print_error "kubectl is not installed or not in PATH"
    exit 1
fi

# Check if Docker is available (if building)
if [[ "$BUILD_IMAGE" == true ]] && ! command -v docker &> /dev/null; then
    print_error "Docker is not installed or not in PATH"
    exit 1
fi

# Build Docker image
if [[ "$BUILD_IMAGE" == true ]]; then
    print_status "Building Docker image: ${IMAGE_NAME}:${IMAGE_TAG}"
    docker build -t "${IMAGE_NAME}:${IMAGE_TAG}" .
    print_success "Docker image built successfully"
fi

# Push image to registry
if [[ "$PUSH_IMAGE" == true ]]; then
    if [[ -z "$REGISTRY" ]]; then
        print_error "Registry URL is required when pushing image"
        exit 1
    fi
    
    print_status "Pushing image to registry: ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
    docker tag "${IMAGE_NAME}:${IMAGE_TAG}" "${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
    docker push "${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
    print_success "Image pushed successfully"
fi

# Deploy metrics-server if requested
if [[ "$DEPLOY_METRICS_SERVER" == true ]]; then
    print_status "Checking if metrics-server is already installed..."
    
    if kubectl get deployment metrics-server -n kube-system &> /dev/null; then
        print_warning "metrics-server is already installed, skipping deployment"
    else
        print_status "Deploying metrics-server..."
        kubectl apply -f k8s/metrics-server.yaml
        
        print_status "Waiting for metrics-server to be ready..."
        kubectl wait --for=condition=available --timeout=300s deployment/metrics-server -n kube-system
        print_success "metrics-server deployed successfully"
    fi
fi

# Deploy to Kubernetes
if [[ "$DEPLOY" == true ]]; then
    print_status "Deploying to Kubernetes namespace: ${NAMESPACE}"
    
    # Check if namespace exists
    if ! kubectl get namespace "$NAMESPACE" &> /dev/null; then
        print_status "Creating namespace: ${NAMESPACE}"
        kubectl create namespace "$NAMESPACE"
    fi
    
    # Update image in deployment if registry is provided
    if [[ -n "$REGISTRY" ]]; then
        print_status "Updating deployment with image: ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
        # Create a temporary kustomization file with the registry image
        cat > k8s/kustomization-temp.yaml << EOF
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: ${NAMESPACE}

resources:
- namespace.yaml
- rbac.yaml
- deployment.yaml
- service.yaml
- ingress.yaml

commonLabels:
  app: k8s-metrics-dashboard
  version: v1.0.0

images:
- name: k8s-metrics-dashboard
  newName: ${REGISTRY}/${IMAGE_NAME}
  newTag: ${IMAGE_TAG}
EOF
        kubectl apply -k k8s/ -f k8s/kustomization-temp.yaml
        rm k8s/kustomization-temp.yaml
    else
        kubectl apply -k k8s/
    fi
    
    print_success "Deployment completed"
    
    # Wait for deployment to be ready
    print_status "Waiting for deployment to be ready..."
    kubectl wait --for=condition=available --timeout=300s deployment/k8s-metrics-dashboard -n "$NAMESPACE"
    print_success "Deployment is ready"
fi

# Port forward
if [[ "$PORT_FORWARD" == true ]]; then
    print_status "Starting port forward to access dashboard..."
    print_success "Dashboard will be available at: http://localhost:8080"
    print_warning "Press Ctrl+C to stop port forwarding"
    kubectl port-forward -n "$NAMESPACE" svc/k8s-metrics-dashboard 8080:80
fi

# Show status if deployed
if [[ "$DEPLOY" == true ]]; then
    echo ""
    print_status "Deployment Status:"
    kubectl get pods -n "$NAMESPACE"
    echo ""
    print_status "Service Status:"
    kubectl get svc -n "$NAMESPACE"
    echo ""
    print_status "To access the dashboard:"
    echo "  kubectl port-forward -n $NAMESPACE svc/k8s-metrics-dashboard 8080:80"
    echo "  Then open: http://localhost:8080"
fi

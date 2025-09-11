# Kubernetes Metrics Dashboard

A comprehensive Kubernetes tool that displays CPU and memory requests vs actual usage metrics with a beautiful web dashboard.

## Features

- **Real-time Metrics**: Shows CPU and memory requests vs actual usage for pods and nodes
- **Interactive Dashboard**: Beautiful web interface with charts and tables
- **Resource Monitoring**: Tracks resource utilization across your cluster
- **Auto-refresh**: Automatically updates metrics every 30 seconds
- **Responsive Design**: Works on desktop and mobile devices
- **Security**: Runs with minimal RBAC permissions and non-root user

## Prerequisites

- Kubernetes cluster (metrics-server can be installed automatically)
- kubectl configured to access your cluster
- Docker (for building the image)

## Quick Start

### 1. Build the Docker Image

```bash
# Build the image
docker build -t k8s-metrics-dashboard:latest .

# Or if using a registry
docker build -t your-registry/k8s-metrics-dashboard:latest .
docker push your-registry/k8s-metrics-dashboard:latest
```

### 2. Deploy to Kubernetes

#### Option A: Deploy with metrics-server (Recommended for new clusters)
```bash
# Deploy metrics-server and dashboard together
./deploy.sh --metrics-server --deploy --port-forward
```

#### Option B: Deploy dashboard only (if metrics-server already exists)
```bash
# Deploy all components
kubectl apply -k k8s/

# Or deploy individually
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/rbac.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/ingress.yaml
```

#### Option C: Deploy metrics-server separately
```bash
# Deploy metrics-server first
kubectl apply -f k8s/metrics-server.yaml

# Then deploy dashboard
kubectl apply -k k8s/
```

### 3. Access the Dashboard

#### Option 1: Port Forward
```bash
kubectl port-forward -n k8s-metrics-dashboard svc/k8s-metrics-dashboard 8080:80
```
Then open http://localhost:8080

#### Option 2: Ingress (if configured)
Add to your `/etc/hosts`:
```
<ingress-ip> k8s-metrics-dashboard.local
```
Then open http://k8s-metrics-dashboard.local

#### Option 3: NodePort Service
Modify the service to use NodePort and access via `<node-ip>:<nodeport>`

## API Endpoints

- `GET /` - Dashboard web interface
- `GET /api/v1/pods` - Pod metrics data
- `GET /api/v1/nodes` - Node metrics data
- `GET /api/v1/health` - Health check

## Dashboard Features

### Summary Cards
- Total number of pods
- Average CPU usage across all pods
- Average memory usage across all pods
- Number of pods with high resource usage (>80%)

### Charts
- CPU usage distribution (Low/Medium/High)
- Memory usage distribution (Low/Medium/High)

### Tables
- **Pods Tab**: Detailed view of all pods with:
  - CPU/Memory requested vs used
  - Usage percentages with progress bars
  - Status indicators (Low/Medium/High usage)
- **Nodes Tab**: Node-level resource utilization

### Interactive Features
- Auto-refresh every 30 seconds
- Manual refresh button
- Responsive design
- Color-coded usage indicators

## Configuration

### Environment Variables
- `PORT`: Server port (default: 8080)
- `GIN_MODE`: Gin framework mode (default: release)

### Resource Requirements
The application is configured with minimal resource requirements:
- CPU: 50m request, 100m limit
- Memory: 64Mi request, 128Mi limit

## Security

- Runs as non-root user (UID 1001)
- Read-only root filesystem
- Minimal RBAC permissions
- No privileged containers
- Security contexts configured

## Troubleshooting

### Metrics Server Not Available
If you see "Failed to fetch metrics data", ensure metrics-server is installed:

```bash
# Check if metrics-server is running
kubectl get pods -n kube-system | grep metrics-server

# Option 1: Use the included metrics-server manifest
kubectl apply -f k8s/metrics-server.yaml

# Option 2: Use the deployment script
./deploy.sh --metrics-server

# Option 3: Install from upstream (alternative)
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

### RBAC Issues
If you get permission errors, check the service account permissions:

```bash
# Check service account
kubectl get sa -n k8s-metrics-dashboard

# Check cluster role binding
kubectl get clusterrolebinding k8s-metrics-dashboard

# Check logs
kubectl logs -n k8s-metrics-dashboard deployment/k8s-metrics-dashboard
```

### Image Pull Issues
If using a private registry, update the image in `k8s/deployment.yaml` and ensure proper image pull secrets are configured.

## Development

### Local Development
```bash
# Run locally (requires kubeconfig)
go run main.go

# Access at http://localhost:8080
```

### Building
```bash
# Build for current platform
go build -o k8s-metrics-dashboard main.go

# Build for Linux (for Docker)
GOOS=linux GOARCH=amd64 go build -o k8s-metrics-dashboard main.go
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is licensed under the MIT License.

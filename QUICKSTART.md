# Quick Start Guide

Get the Kubernetes Metrics Dashboard up and running in minutes!

## Prerequisites

- Kubernetes cluster (metrics-server can be installed automatically)
- kubectl configured to access your cluster
- Docker (for building the image)

## Option 1: Quick Deploy (Recommended)

Use the deployment script for the easiest setup:

```bash
# Make the script executable (if not already)
chmod +x deploy.sh

# Option A: Deploy with metrics-server (recommended for new clusters)
./deploy.sh --metrics-server --build --deploy --port-forward

# Option B: Deploy without metrics-server (if already installed)
./deploy.sh --build --deploy --port-forward
```

This will:
1. Deploy metrics-server (if requested and not already installed)
2. Build the Docker image
3. Deploy to your Kubernetes cluster
4. Set up port forwarding
5. Open the dashboard at http://localhost:8080

## Option 2: Manual Deployment

### 1. Build the Image
```bash
docker build -t k8s-metrics-dashboard:latest .
```

### 2. Deploy to Kubernetes

#### If you need metrics-server:
```bash
# Deploy metrics-server first
kubectl apply -f k8s/metrics-server.yaml

# Then deploy dashboard
kubectl apply -k k8s/
```

#### If metrics-server is already installed:
```bash
kubectl apply -k k8s/
```

### 3. Access the Dashboard
```bash
kubectl port-forward -n k8s-metrics-dashboard svc/k8s-metrics-dashboard 8080:80
```

Then open http://localhost:8080 in your browser.

## Option 3: Using Make

```bash
# Build and deploy
make build
make deploy
make port-forward
```

## What You'll See

The dashboard provides:

- **Summary Cards**: Total pods, average CPU/memory usage, high usage alerts
- **Charts**: Visual distribution of resource usage across your cluster
- **Pods Table**: Detailed view of all pods with resource requests vs usage
- **Nodes Table**: Node-level resource utilization
- **Auto-refresh**: Updates every 30 seconds automatically

## Troubleshooting

### "Failed to fetch metrics data" Error
This usually means metrics-server is not installed:

```bash
# Check if metrics-server is running
kubectl get pods -n kube-system | grep metrics-server

# Install metrics-server using the included manifest
kubectl apply -f k8s/metrics-server.yaml

# Or use the deployment script
./deploy.sh --metrics-server
```

### Permission Errors
Check the service account permissions:

```bash
# Check logs
kubectl logs -n k8s-metrics-dashboard deployment/k8s-metrics-dashboard

# Check RBAC
kubectl get clusterrolebinding k8s-metrics-dashboard
```

### Image Pull Issues
If using a private registry, update the image in `k8s/deployment.yaml`:

```yaml
image: your-registry.com/k8s-metrics-dashboard:latest
```

## Next Steps

- **Customize**: Modify the dashboard styling in `static/css/`
- **Extend**: Add new metrics by updating the Go backend
- **Scale**: Deploy to production with proper ingress and SSL
- **Monitor**: Set up alerts based on the metrics data

## Clean Up

To remove the dashboard:

```bash
kubectl delete -k k8s/
```

Or use the deployment script:

```bash
./deploy.sh --delete
```

## Need Help?

- Check the full [README.md](README.md) for detailed documentation
- Review the [troubleshooting section](README.md#troubleshooting)
- Open an issue if you encounter problems

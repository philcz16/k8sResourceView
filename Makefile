# Makefile for Kubernetes Metrics Dashboard

# Variables
IMAGE_NAME = k8s-metrics-dashboard
IMAGE_TAG = latest
REGISTRY = 
NAMESPACE = k8s-metrics-dashboard

# Build the Docker image
.PHONY: build
build:
	docker build -t $(IMAGE_NAME):$(IMAGE_TAG) .

# Build and push to registry
.PHONY: push
push: build
ifneq ($(REGISTRY),)
	docker tag $(IMAGE_NAME):$(IMAGE_TAG) $(REGISTRY)/$(IMAGE_NAME):$(IMAGE_TAG)
	docker push $(REGISTRY)/$(IMAGE_NAME):$(IMAGE_TAG)
else
	@echo "Please set REGISTRY variable to push image"
	@echo "Example: make push REGISTRY=your-registry.com"
endif

# Deploy metrics-server
.PHONY: deploy-metrics-server
deploy-metrics-server:
	kubectl apply -f k8s/metrics-server.yaml

# Deploy to Kubernetes
.PHONY: deploy
deploy:
	kubectl apply -k k8s/

# Deploy with custom image
.PHONY: deploy-image
deploy-image:
	kubectl set image deployment/$(IMAGE_NAME) $(IMAGE_NAME)=$(REGISTRY)/$(IMAGE_NAME):$(IMAGE_TAG) -n $(NAMESPACE)

# Delete from Kubernetes
.PHONY: delete
delete:
	kubectl delete -k k8s/

# Delete metrics-server
.PHONY: delete-metrics-server
delete-metrics-server:
	kubectl delete -f k8s/metrics-server.yaml

# Port forward to access dashboard
.PHONY: port-forward
port-forward:
	kubectl port-forward -n $(NAMESPACE) svc/$(IMAGE_NAME) 8080:80

# Check deployment status
.PHONY: status
status:
	kubectl get pods -n $(NAMESPACE)
	kubectl get svc -n $(NAMESPACE)
	kubectl get ingress -n $(NAMESPACE)

# View logs
.PHONY: logs
logs:
	kubectl logs -n $(NAMESPACE) deployment/$(IMAGE_NAME) -f

# Run locally (requires kubeconfig)
.PHONY: run
run:
	go run main.go

# Build Go binary
.PHONY: build-binary
build-binary:
	go build -o $(IMAGE_NAME) main.go

# Clean up
.PHONY: clean
clean:
	rm -f $(IMAGE_NAME)
	docker rmi $(IMAGE_NAME):$(IMAGE_TAG) 2>/dev/null || true

# Install dependencies
.PHONY: deps
deps:
	go mod download
	go mod tidy

# Run tests
.PHONY: test
test:
	go test ./...

# Format code
.PHONY: fmt
fmt:
	go fmt ./...

# Lint code
.PHONY: lint
lint:
	golangci-lint run

# Help
.PHONY: help
help:
	@echo "Available targets:"
	@echo "  build        - Build Docker image"
	@echo "  push         - Build and push to registry (set REGISTRY variable)"
	@echo "  deploy       - Deploy to Kubernetes"
	@echo "  deploy-image - Deploy with custom image"
	@echo "  deploy-metrics-server - Deploy metrics-server"
	@echo "  delete       - Delete from Kubernetes"
	@echo "  delete-metrics-server - Delete metrics-server"
	@echo "  port-forward - Port forward to access dashboard"
	@echo "  status       - Check deployment status"
	@echo "  logs         - View application logs"
	@echo "  run          - Run locally"
	@echo "  build-binary - Build Go binary"
	@echo "  clean        - Clean up build artifacts"
	@echo "  deps         - Install Go dependencies"
	@echo "  test         - Run tests"
	@echo "  fmt          - Format code"
	@echo "  lint         - Lint code"
	@echo "  help         - Show this help"

package main

import (
	"context"
	"fmt"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"time"

	"github.com/gin-gonic/gin"
	corev1 "k8s.io/api/core/v1"
	"k8s.io/apimachinery/pkg/api/resource"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/client-go/kubernetes"
	"k8s.io/client-go/rest"
	"k8s.io/client-go/tools/clientcmd"
	"k8s.io/client-go/util/homedir"
	metricsv1beta1 "k8s.io/metrics/pkg/apis/metrics/v1beta1"
	metricsclientset "k8s.io/metrics/pkg/client/clientset/versioned"
)

type PodMetrics struct {
	Name      string  `json:"name"`
	Namespace string  `json:"namespace"`
	CPU       CPUInfo `json:"cpu"`
	Memory    MemInfo `json:"memory"`
}

type CPUInfo struct {
	Requested string  `json:"requested"`
	Used      string  `json:"used"`
	UsedValue float64 `json:"usedValue"`
}

type MemInfo struct {
	Requested string  `json:"requested"`
	Used      string  `json:"used"`
	UsedValue float64 `json:"usedValue"`
}

type MetricsCollector struct {
	clientset        *kubernetes.Clientset
	metricsClientset *metricsclientset.Clientset
}

func NewMetricsCollector() (*MetricsCollector, error) {
	var config *rest.Config
	var err error

	// Try in-cluster config first
	config, err = rest.InClusterConfig()
	if err != nil {
		// Fall back to kubeconfig
		var kubeconfig string
		if home := homedir.HomeDir(); home != "" {
			kubeconfig = filepath.Join(home, ".kube", "config")
		}
		config, err = clientcmd.BuildConfigFromFlags("", kubeconfig)
		if err != nil {
			return nil, fmt.Errorf("failed to get kubernetes config: %v", err)
		}
	}

	clientset, err := kubernetes.NewForConfig(config)
	if err != nil {
		return nil, fmt.Errorf("failed to create kubernetes client: %v", err)
	}

	metricsClientset, err := metricsclientset.NewForConfig(config)
	if err != nil {
		return nil, fmt.Errorf("failed to create metrics client: %v", err)
	}

	return &MetricsCollector{
		clientset:        clientset,
		metricsClientset: metricsClientset,
	}, nil
}

func (mc *MetricsCollector) GetPodMetrics() ([]PodMetrics, error) {
	ctx := context.Background()
	var allMetrics []PodMetrics

	// Get all pods
	pods, err := mc.clientset.CoreV1().Pods("").List(ctx, metav1.ListOptions{})
	if err != nil {
		return nil, fmt.Errorf("failed to list pods: %v", err)
	}

	// Get pod metrics
	podMetrics, err := mc.metricsClientset.MetricsV1beta1().PodMetricses("").List(ctx, metav1.ListOptions{})
	if err != nil {
		return nil, fmt.Errorf("failed to list pod metrics: %v", err)
	}

	// Create a map for quick lookup
	metricsMap := make(map[string]*metricsv1beta1.PodMetrics)
	for i := range podMetrics.Items {
		key := fmt.Sprintf("%s/%s", podMetrics.Items[i].Namespace, podMetrics.Items[i].Name)
		metricsMap[key] = &podMetrics.Items[i]
	}

	// Combine pod info with metrics
	for _, pod := range pods.Items {
		key := fmt.Sprintf("%s/%s", pod.Namespace, pod.Name)
		metrics, exists := metricsMap[key]

		podMetric := PodMetrics{
			Name:      pod.Name,
			Namespace: pod.Namespace,
		}

		// Calculate requested resources
		var cpuRequested, memRequested resource.Quantity
		for _, container := range pod.Spec.Containers {
			if container.Resources.Requests != nil {
				if cpu := container.Resources.Requests[corev1.ResourceCPU]; !cpu.IsZero() {
					cpuRequested.Add(cpu)
				}
				if mem := container.Resources.Requests[corev1.ResourceMemory]; !mem.IsZero() {
					memRequested.Add(mem)
				}
			}
		}

		podMetric.CPU.Requested = cpuRequested.String()
		podMetric.Memory.Requested = memRequested.String()

		// Get actual usage
		if exists {
			var cpuUsed, memUsed resource.Quantity
			for _, container := range metrics.Containers {
				cpuUsed.Add(container.Usage[corev1.ResourceCPU])
				memUsed.Add(container.Usage[corev1.ResourceMemory])
			}
			podMetric.CPU.Used = cpuUsed.String()
			podMetric.Memory.Used = memUsed.String()

			// Convert to numeric values for calculations
			podMetric.CPU.UsedValue = float64(cpuUsed.MilliValue()) / 1000.0             // Convert to cores
			podMetric.Memory.UsedValue = float64(memUsed.Value()) / (1024 * 1024 * 1024) // Convert to GB
		}

		allMetrics = append(allMetrics, podMetric)
	}

	return allMetrics, nil
}

func (mc *MetricsCollector) GetNodeMetrics() ([]PodMetrics, error) {
	ctx := context.Background()
	var allMetrics []PodMetrics

	// Get all nodes
	nodes, err := mc.clientset.CoreV1().Nodes().List(ctx, metav1.ListOptions{})
	if err != nil {
		return nil, fmt.Errorf("failed to list nodes: %v", err)
	}

	// Get node metrics
	nodeMetrics, err := mc.metricsClientset.MetricsV1beta1().NodeMetricses().List(ctx, metav1.ListOptions{})
	if err != nil {
		return nil, fmt.Errorf("failed to list node metrics: %v", err)
	}

	// Create a map for quick lookup
	metricsMap := make(map[string]*metricsv1beta1.NodeMetrics)
	for i := range nodeMetrics.Items {
		metricsMap[nodeMetrics.Items[i].Name] = &nodeMetrics.Items[i]
	}

	// Combine node info with metrics
	for _, node := range nodes.Items {
		metrics, exists := metricsMap[node.Name]

		nodeMetric := PodMetrics{
			Name:      node.Name,
			Namespace: "nodes",
		}

		// Get node capacity
		cpuCapacity := node.Status.Capacity[corev1.ResourceCPU]
		memCapacity := node.Status.Capacity[corev1.ResourceMemory]

		nodeMetric.CPU.Requested = cpuCapacity.String()
		nodeMetric.Memory.Requested = memCapacity.String()

		// Get actual usage
		if exists {
			cpuUsed := metrics.Usage[corev1.ResourceCPU]
			memUsed := metrics.Usage[corev1.ResourceMemory]

			nodeMetric.CPU.Used = cpuUsed.String()
			nodeMetric.Memory.Used = memUsed.String()

			// Convert to numeric values for calculations
			nodeMetric.CPU.UsedValue = float64(cpuUsed.MilliValue()) / 1000.0             // Convert to cores
			nodeMetric.Memory.UsedValue = float64(memUsed.Value()) / (1024 * 1024 * 1024) // Convert to GB
		}

		allMetrics = append(allMetrics, nodeMetric)
	}

	return allMetrics, nil
}

func main() {
	collector, err := NewMetricsCollector()
	if err != nil {
		log.Fatalf("Failed to create metrics collector: %v", err)
	}

	// Set Gin mode
	if os.Getenv("GIN_MODE") == "" {
		gin.SetMode(gin.ReleaseMode)
	}

	r := gin.Default()

	// Serve static files
	r.Static("/static", "./static")
	r.LoadHTMLGlob("templates/*")

	// Dashboard route
	r.GET("/", func(c *gin.Context) {
		c.HTML(http.StatusOK, "dashboard.html", gin.H{
			"title": "Kubernetes Metrics Dashboard",
		})
	})

	// API routes
	api := r.Group("/api/v1")
	{
		api.GET("/pods", func(c *gin.Context) {
			metrics, err := collector.GetPodMetrics()
			if err != nil {
				c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
				return
			}
			c.JSON(http.StatusOK, metrics)
		})

		api.GET("/nodes", func(c *gin.Context) {
			metrics, err := collector.GetNodeMetrics()
			if err != nil {
				c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
				return
			}
			c.JSON(http.StatusOK, metrics)
		})

		api.GET("/health", func(c *gin.Context) {
			c.JSON(http.StatusOK, gin.H{
				"status":    "healthy",
				"timestamp": time.Now().Unix(),
			})
		})
	}

	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}

	log.Printf("Starting server on port %s", port)
	log.Fatal(r.Run(":" + port))
}

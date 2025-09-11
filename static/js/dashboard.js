let cpuChart, memoryChart;
let podsData = [];
let nodesData = [];

// Initialize charts
function initCharts() {
    const cpuCtx = document.getElementById('cpuChart').getContext('2d');
    const memoryCtx = document.getElementById('memoryChart').getContext('2d');

    cpuChart = new Chart(cpuCtx, {
        type: 'doughnut',
        data: {
            labels: ['Low Usage', 'Medium Usage', 'High Usage'],
            datasets: [{
                data: [0, 0, 0],
                backgroundColor: ['#28a745', '#ffc107', '#dc3545'],
                borderWidth: 2,
                borderColor: '#fff'
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
                legend: {
                    position: 'bottom'
                }
            }
        }
    });

    memoryChart = new Chart(memoryCtx, {
        type: 'doughnut',
        data: {
            labels: ['Low Usage', 'Medium Usage', 'High Usage'],
            datasets: [{
                data: [0, 0, 0],
                backgroundColor: ['#17a2b8', '#ffc107', '#dc3545'],
                borderWidth: 2,
                borderColor: '#fff'
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: {
                legend: {
                    position: 'bottom'
                }
            }
        }
    });
}

// Parse resource string to numeric value
function parseResource(resourceStr) {
    if (!resourceStr || resourceStr === '0') return 0;
    
    // Handle different units
    if (resourceStr.includes('m')) {
        return parseFloat(resourceStr.replace('m', '')) / 1000;
    } else if (resourceStr.includes('Ki')) {
        return parseFloat(resourceStr.replace('Ki', '')) / (1024 * 1024);
    } else if (resourceStr.includes('Mi')) {
        return parseFloat(resourceStr.replace('Mi', '')) / 1024;
    } else if (resourceStr.includes('Gi')) {
        return parseFloat(resourceStr.replace('Gi', ''));
    } else if (resourceStr.includes('K')) {
        return parseFloat(resourceStr.replace('K', '')) / (1024 * 1024);
    } else if (resourceStr.includes('M')) {
        return parseFloat(resourceStr.replace('M', '')) / 1024;
    } else if (resourceStr.includes('G')) {
        return parseFloat(resourceStr.replace('G', ''));
    }
    
    return parseFloat(resourceStr) || 0;
}

// Calculate usage percentage
function calculateUsagePercentage(used, requested) {
    if (requested === 0) return 0;
    return Math.min((used / requested) * 100, 100);
}

// Get status indicator based on usage
function getStatusIndicator(usage) {
    if (usage >= 80) return '<span class="status-indicator status-danger"></span>High';
    if (usage >= 60) return '<span class="status-indicator status-warning"></span>Medium';
    return '<span class="status-indicator status-healthy"></span>Low';
}

// Update summary cards
function updateSummaryCards() {
    const totalPods = podsData.length;
    let totalCpuUsage = 0;
    let totalMemoryUsage = 0;
    let highUsagePods = 0;

    podsData.forEach(pod => {
        const cpuUsed = parseResource(pod.cpu.used);
        const cpuRequested = parseResource(pod.cpu.requested);
        const memUsed = parseResource(pod.memory.used);
        const memRequested = parseResource(pod.memory.requested);

        const cpuUsage = calculateUsagePercentage(cpuUsed, cpuRequested);
        const memUsage = calculateUsagePercentage(memUsed, memRequested);

        totalCpuUsage += cpuUsage;
        totalMemoryUsage += memUsage;

        if (cpuUsage >= 80 || memUsage >= 80) {
            highUsagePods++;
        }
    });

    document.getElementById('totalPods').textContent = totalPods;
    document.getElementById('avgCpuUsage').textContent = totalPods > 0 ? (totalCpuUsage / totalPods).toFixed(1) + '%' : '0%';
    document.getElementById('avgMemoryUsage').textContent = totalPods > 0 ? (totalMemoryUsage / totalPods).toFixed(1) + '%' : '0%';
    document.getElementById('highUsagePods').textContent = highUsagePods;
}

// Update charts
function updateCharts() {
    let cpuLow = 0, cpuMedium = 0, cpuHigh = 0;
    let memLow = 0, memMedium = 0, memHigh = 0;

    podsData.forEach(pod => {
        const cpuUsed = parseResource(pod.cpu.used);
        const cpuRequested = parseResource(pod.cpu.requested);
        const memUsed = parseResource(pod.memory.used);
        const memRequested = parseResource(pod.memory.requested);

        const cpuUsage = calculateUsagePercentage(cpuUsed, cpuRequested);
        const memUsage = calculateUsagePercentage(memUsed, memRequested);

        // CPU categorization
        if (cpuUsage >= 80) cpuHigh++;
        else if (cpuUsage >= 60) cpuMedium++;
        else cpuLow++;

        // Memory categorization
        if (memUsage >= 80) memHigh++;
        else if (memUsage >= 60) memMedium++;
        else memLow++;
    });

    cpuChart.data.datasets[0].data = [cpuLow, cpuMedium, cpuHigh];
    memoryChart.data.datasets[0].data = [memLow, memMedium, memHigh];
    
    cpuChart.update();
    memoryChart.update();
}

// Update pods table
function updatePodsTable() {
    const tbody = document.getElementById('podsTableBody');
    tbody.innerHTML = '';

    podsData.forEach(pod => {
        const cpuUsed = parseResource(pod.cpu.used);
        const cpuRequested = parseResource(pod.cpu.requested);
        const memUsed = parseResource(pod.memory.used);
        const memRequested = parseResource(pod.memory.requested);

        const cpuUsage = calculateUsagePercentage(cpuUsed, cpuRequested);
        const memUsage = calculateUsagePercentage(memUsed, memRequested);

        const row = document.createElement('tr');
        row.innerHTML = `
            <td><strong>${pod.name}</strong></td>
            <td><span class="badge bg-secondary">${pod.namespace}</span></td>
            <td>${pod.cpu.requested || '0'}</td>
            <td>${pod.cpu.used || '0'}</td>
            <td>
                <div class="progress" style="height: 20px;">
                    <div class="progress-bar ${cpuUsage >= 80 ? 'bg-danger' : cpuUsage >= 60 ? 'bg-warning' : 'bg-success'}" 
                         style="width: ${cpuUsage}%">${cpuUsage.toFixed(1)}%</div>
                </div>
            </td>
            <td>${pod.memory.requested || '0'}</td>
            <td>${pod.memory.used || '0'}</td>
            <td>
                <div class="progress" style="height: 20px;">
                    <div class="progress-bar ${memUsage >= 80 ? 'bg-danger' : memUsage >= 60 ? 'bg-warning' : 'bg-info'}" 
                         style="width: ${memUsage}%">${memUsage.toFixed(1)}%</div>
                </div>
            </td>
            <td>${getStatusIndicator(Math.max(cpuUsage, memUsage))}</td>
        `;
        tbody.appendChild(row);
    });
}

// Update nodes table
function updateNodesTable() {
    const tbody = document.getElementById('nodesTableBody');
    tbody.innerHTML = '';

    nodesData.forEach(node => {
        const cpuUsed = parseResource(node.cpu.used);
        const cpuRequested = parseResource(node.cpu.requested);
        const memUsed = parseResource(node.memory.used);
        const memRequested = parseResource(node.memory.requested);

        const cpuUsage = calculateUsagePercentage(cpuUsed, cpuRequested);
        const memUsage = calculateUsagePercentage(memUsed, memRequested);

        const row = document.createElement('tr');
        row.innerHTML = `
            <td><strong>${node.name}</strong></td>
            <td>${node.cpu.requested || '0'}</td>
            <td>${node.cpu.used || '0'}</td>
            <td>
                <div class="progress" style="height: 20px;">
                    <div class="progress-bar ${cpuUsage >= 80 ? 'bg-danger' : cpuUsage >= 60 ? 'bg-warning' : 'bg-success'}" 
                         style="width: ${cpuUsage}%">${cpuUsage.toFixed(1)}%</div>
                </div>
            </td>
            <td>${node.memory.requested || '0'}</td>
            <td>${node.memory.used || '0'}</td>
            <td>
                <div class="progress" style="height: 20px;">
                    <div class="progress-bar ${memUsage >= 80 ? 'bg-danger' : memUsage >= 60 ? 'bg-warning' : 'bg-info'}" 
                         style="width: ${memUsage}%">${memUsage.toFixed(1)}%</div>
                </div>
            </td>
            <td>${getStatusIndicator(Math.max(cpuUsage, memUsage))}</td>
        `;
        tbody.appendChild(row);
    });
}

// Fetch data from API
async function fetchData() {
    try {
        const [podsResponse, nodesResponse] = await Promise.all([
            fetch('/api/v1/pods'),
            fetch('/api/v1/nodes')
        ]);

        if (!podsResponse.ok || !nodesResponse.ok) {
            throw new Error('Failed to fetch data');
        }

        podsData = await podsResponse.json();
        nodesData = await nodesResponse.json();

        updateSummaryCards();
        updateCharts();
        updatePodsTable();
        updateNodesTable();

        document.getElementById('lastUpdate').textContent = new Date().toLocaleTimeString();
    } catch (error) {
        console.error('Error fetching data:', error);
        alert('Failed to fetch metrics data. Please check if the metrics server is running.');
    }
}

// Refresh data
function refreshData() {
    const refreshBtn = document.querySelector('.refresh-btn i');
    refreshBtn.classList.add('fa-spin');
    
    fetchData().finally(() => {
        setTimeout(() => {
            refreshBtn.classList.remove('fa-spin');
        }, 500);
    });
}

// Initialize dashboard
document.addEventListener('DOMContentLoaded', function() {
    initCharts();
    fetchData();
    
    // Auto-refresh every 30 seconds
    setInterval(fetchData, 30000);
});

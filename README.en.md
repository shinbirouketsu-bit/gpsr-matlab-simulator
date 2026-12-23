# GPSR Routing Protocol Simulator in MATLAB

[中文](README.md) | **English**

An interactive simulator of GPSR (Greedy Perimeter Stateless Routing), covering greedy forwarding, Gabriel-graph planarization and perimeter forwarding.

![Screenshot](docs/screenshot.png)

The user interface is in Chinese; the button names are translated below.

## Usage

Developed and tested on MATLAB R2024b. No additional toolboxes are required. From this directory, run:

```matlab
gpsr_simulator
```

1. Create a topology with 随机生成 (random), 手绘节点 (draw nodes, then 完成手绘 to finish), 贪婪演示 (greedy demo) or 周界演示 (perimeter demo).
2. Click a source node and then a destination node on the canvas. The route is computed and drawn (red = greedy, green = perimeter).
3. Once a route is shown, drag any node or change the communication radius (通信半径) and the route updates immediately. Use 重新选点 to pick new endpoints.
4. 性能仿真 (performance) reports delivery rate, average hop count and routing-void rate for different node counts. 清空 clears everything.

The algorithm can also be called directly:

```matlab
net = gpsr_network(100*rand(1,50), 100*rand(1,50), 25);
[path, hopMode, info] = gpsr_route(net, 1, 2);   % hopMode: 0 = greedy, 1 = perimeter
```

## Algorithm

- **Greedy forwarding**: forward to the neighbor closest to the destination, provided it is closer than the current node.
- **Planarization**: keep edge uv only if the circle with diameter uv, boundary included, contains no other node.
- **Perimeter forwarding**: when no neighbor is closer, route around the void on the planar graph using the right-hand rule.
  - Return to greedy forwarding on reaching a node closer to the destination than the entry point Lp.
  - Change faces when the next edge crosses the line Lp–D at a point closer to the destination.
  - Declare the destination unreachable when the first edge of the current face, e0, is about to be traversed again.

## Files

| File | Contents |
|---|---|
| `gpsr_simulator.m` | Graphical interface |
| `gpsr_route.m` | GPSR routing algorithm |
| `gpsr_network.m` | Adjacency matrix and Gabriel graph |
| `gpsr_performance.m` | Performance statistics |
| `tests/` | Automated tests; run with `runtests('tests')` |

The tests compare routing results with graph connectivity on random topologies and on grids with holes: connected pairs must be delivered, and disconnected pairs must be reported as failures.

## Model assumptions

Node positions are distinct, all nodes share one communication radius, links are bidirectional and lossless, and nodes stay still while a packet is being routed. The MAC layer, beacon exchange and position errors caused by mobility are not modeled.

## Reference

B. Karp and H. T. Kung, "GPSR: Greedy Perimeter Stateless Routing for Wireless Networks," *Proc. ACM MobiCom*, 2000.

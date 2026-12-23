# GPSR 路由协议 MATLAB 仿真

GPSR（Greedy Perimeter Stateless Routing，贪婪周界无状态路由）的可视化仿真，包含贪婪转发、Gabriel 图平面化和周界转发。

*An interactive MATLAB simulator of the GPSR geographic routing protocol: greedy forwarding, Gabriel-graph planarization and perimeter (right-hand rule) recovery.*

![界面截图](docs/screenshot.png)

## 运行

在 MATLAB R2024b 上开发和测试，不需要额外工具箱。进入本目录后运行：

```matlab
gpsr_simulator
```

1. 点【随机生成】、【手绘节点】、【贪婪演示】或【周界演示】得到拓扑。
2. 在画布上依次点击源节点和目的节点，自动计算并画出路径（红=贪婪，绿=周界）。
3. 路径算出后可以拖动任意节点，或修改通信半径，路径会实时更新。
4. 【性能仿真】统计不同节点数下的投递率、平均跳数和路由空洞率。

也可以只调用算法：

```matlab
net = gpsr_network(100*rand(1,50), 100*rand(1,50), 25);
[path, hopMode, info] = gpsr_route(net, 1, 2);   % hopMode：0 = 贪婪，1 = 周界
```

## 算法

- **贪婪转发**：转发给离目的节点最近、且比自己更近的邻居。
- **平面化**：以边 uv 为直径的圆内（含圆周）没有其他节点时才保留该边。
- **周界转发**：没有更近的邻居时，在平面图上按右手规则绕过空洞。
  - 到达比进入点 Lp 更接近目的节点的位置，恢复贪婪转发。
  - 下一条边在更靠近目的节点处穿过 Lp–D 连线时换面。
  - 再次走到当前面的第一条边 e0 时，判定目的节点不可达。

## 文件

| 文件 | 内容 |
|---|---|
| `gpsr_simulator.m` | 图形界面 |
| `gpsr_route.m` | GPSR 路由算法 |
| `gpsr_network.m` | 邻接矩阵与 Gabriel 平面图 |
| `gpsr_performance.m` | 性能统计 |
| `tests/` | 自动测试，用 `runtests('tests')` 运行 |

测试会在随机拓扑和带空洞的网格上，把路由结果与图的连通性逐一比对：连通的节点对必须送达，不连通的必须判定失败。

## 模型假设

节点坐标互不相同，所有节点通信半径相同，链路双向且无丢包，每次路由过程中节点静止。不模拟 MAC 层、信标交换和移动过程中的位置误差。

## 参考文献

B. Karp and H. T. Kung, "GPSR: Greedy Perimeter Stateless Routing for Wireless Networks," *Proc. ACM MobiCom*, 2000.

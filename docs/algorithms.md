# Mathematical notes

## The inverse problem

The model is $m=(a,b)^T$, with intercept $a$ first and slope $b$ second. The forward calculation at $x_i$ is $y_i^{\mathrm{cal}}=a+bx_i$. The vertical residual $r_i=y_i^{\mathrm{obs}}-y_i^{\mathrm{cal}}$ gives the side length $|r_i|$ of a square with area $r_i^2$. Both data axes use the same length per unit. Blue indicates $r_i>0$ and red indicates $r_i<0$. Both contribute nonnegative area.

Writing the rows of $G$ as $(1,x_i)$, the full objective is

$$
\Phi(m)=\|Gm-d\|_2^2,\qquad
\nabla\Phi(m)=2G^T(Gm-d),\qquad H=2G^TG.
$$

RMSE is $\sqrt{\Phi/N}$. All three modules minimize the same full SSE for the regression objective. The direct reference uses Julia’s least-squares solve `G \ d`. For a rank-deficient data matrix, the plot marks one representative of the minimizing set and local optimizers use numerical line searches. Changing the noise amplitude preserves the seeded standard-normal samples and any manual vertical offsets. Regenerating advances the seed and clears the manual offsets. See the [Julia LinearAlgebra reference](https://docs.julialang.org/en/v1/stdlib/LinearAlgebra/).

## Objective landscapes

| Objective | Shape | Global minimizers |
| --- | --- | --- |
| Linear least squares | Convex quadratic, with a positive-definite Hessian for a full-rank design matrix | The direct reference |
| Sphere | Convex and isotropic | $(0,0)$ |
| Rotated ellipsoid | Convex quadratic, increasingly ill-conditioned as $\kappa$ grows | $(0,0)$ |
| Rosenbrock | Nonconvex with a curved, narrow valley | $(1,1)$ |
| Himmelblau | Nonconvex with four equal global minima | The four plotted stars |
| Rastrigin | Nonconvex with many suboptimal local minima | $(0,0)$ |

The contours use either the raw objective or $\log_{10}(1+f)$. The 3D surface and its trajectory use the same scale as its landscape. The convergence plot’s **Log y** option uses $\log_{10}(\max(v,10^{-14}))$ for finite metrics. The ellipsoid’s coordinates are $u=x\cos\theta+y\sin\theta$ and $v=-x\sin\theta+y\cos\theta$. The ratio of its Hessian eigenvalues equals $\kappa$.

A linear forward model can yield a quadratic objective, as in the regression here. Nonlinearity describes how outputs vary with the input. Nonconvexity describes the shape of the objective and allows basins separated by barriers. Himmelblau demonstrates non-uniqueness because several models attain the same global objective. Rastrigin demonstrates local convergence above a known global value.

## Gradient methods

Gradient descent takes $p_k=-g_k$, where $g_k=\nabla f(m_k)$, and updates $m_{k+1}=m_k+\alpha_kp_k$. A fixed rate exposes slow progress, oscillation, and divergence. For a positive-definite quadratic, the exact rate is $g_k^Tg_k/(g_k^THg_k)$. Armijo backtracking shrinks the trial rate until it satisfies

$$
f(m_k+\alpha_kp_k)\le f(m_k)+c_1\alpha_k g_k^Tp_k .
$$

For a positive-definite quadratic, linear CG uses $q=2G^Td$ in the regression case and initializes $r_0=q-Hm_0$, $p_0=r_0$. Each update computes

$$
\alpha_k=\frac{r_k^Tr_k}{p_k^THp_k},\quad r_{k+1}=r_k-\alpha_kHp_k,\quad
\beta_k=\frac{r_{k+1}^Tr_{k+1}}{r_k^Tr_k},\quad p_{k+1}=r_{k+1}+\beta_kp_k.
$$

It reaches a solution in at most two iterations in exact arithmetic for these two-parameter problems. The display reports $p_k^THp_{k+1}$ for linear CG and $p_k^Tp_{k+1}$ for exact steepest descent. Floating-point arithmetic and the tolerance affect the observed values. Linear CG counts one initial gradient calculation. Its subsequent residuals are recurrence updates.

Nonlinear CG uses $p_{k+1}=-g_{k+1}+\beta_kp_k$. Fletcher–Reeves divides $g_{k+1}^Tg_{k+1}$ by $g_k^Tg_k$. Polak–Ribière Plus uses $\max(0,g_{k+1}^T(g_{k+1}-g_k)/(g_k^Tg_k))$. A bracketing and bisection search enforces Armijo decrease and strong Wolfe curvature $|g_{k+1}^Tp_k|\le c_2|g_k^Tp_k|$. The solver restarts with the negative gradient when the direction loses descent or a conjugate-direction search fails. A failed steepest-descent retry ends the run with a line-search failure.

The gradient and search arrows use a common display length. Movement arrows connect successive models. The landscape bounds determine the plotted area. The numerical diagnostics report when an unconstrained iterate leaves that area. A gradient below the configured tolerance indicates a stationary candidate. The objective gap and distance to the nearest known minimizer help interpret it. Evaluation counters include trial evaluations during a line search and exclude contour sampling and replay.

See Singiresu S. Rao, *Engineering Optimization: Theory and Practice*, 4th ed., §§6.6.1, 6.9, and 6.10, for conjugate directions, steepest descent, and Fletcher–Reeves. The PDF is included in the project directory.

## Differential evolution

The population starts uniformly within the indicated search bounds. Comparison mode copies the same population into each strategy and gives each strategy its own deterministic random stream. The same seed and strategy reproduce the same sequence in either mode.

| Strategy | Raw mutant |
| --- | --- |
| DE/rand/1/bin | $x_{r_1}+F(x_{r_2}-x_{r_3})$ |
| DE/best/1/bin | $x_{\mathrm{best}}+F(x_{r_1}-x_{r_2})$ |
| DE/current-to-best/1/bin | $x_i+F(x_{\mathrm{best}}-x_i)+F(x_{r_1}-x_{r_2})$ |

Donor indices are distinct. They exclude the target and, for the best-based strategies, the designated best individual. All targets are processed against the same parent population. Reflection folds overshoots back into each interval, including multiple boundary crossings. Binomial crossover takes a coordinate from the reflected mutant with probability $CR$ and forces one randomly chosen coordinate to come from that mutant. Greedy selection accepts the trial when its objective is finite and no greater than the parent’s cached value.

Each strategy uses $NP$ evaluations at initialization and $NP$ per complete generation. The run stops if the remaining budget cannot fund a full generation. Replay and the inspector read recorded objective values, coordinates, and random choices.

Population diversity is the root mean squared Euclidean distance to the population centroid. The normalized option divides coordinate differences by their search widths before taking the norm. Acceptance ratio is the accepted-offspring count divided by population size and is undefined at initialization. Normalized diversity below $10^{-5}$ with a remaining objective gap is flagged as population collapse above the known minimum. An objective gap within $10^{-8}\max(1,|f^*|)$ is flagged as near the known minimum value. The display reports these indicators alongside the run’s budget or numerical status.

Differential evolution uses function values and typically requires more evaluations per update than the local gradient methods here. The comparison illustrates how strategies trade exploration across the search space against concentration around the current best. Performance depends on the landscape, settings, and initial population.

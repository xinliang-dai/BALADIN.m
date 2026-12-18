function [alpha] = fraction2boundary(x,dx,tau)
    % fraction2boundary - Limit a Newton step to preserve positivity.
    %
    %   alpha = fraction2boundary(x,dx,tau)
    %
    %   For a positive vector x and 0 < tau < 1, return the largest
    %   step alpha in [0,1] satisfying the componentwise condition
    %
    %       x + alpha*dx >= (1-tau)*x.
    %
    %   In BALADIN, x here denotes either the slack vector s or the
    %   inequality multipliers lam_iq. The two vectors have independent
    %   step lengths. The coordinator takes the minimum across regions
    %   for each of them before applying the step.
    %
    %   Example
    %     alpha = fraction2boundary([2; 1],[-4; 1],0.9)   % 0.45
    %
    % See also decoupledNLP.solve_nlp_sqp, run_distributed_algorithm.

    % Only decreasing entries can reach zero. For each such entry k,
    % alpha <= tau*x(k)/(-dx(k)). An empty block imposes no restriction.
    k = find(dx<0);
    if isempty(k)
        alpha = 1;
    else
        alpha = min([min(tau*x(k) ./ -dx(k)),1]);
    end
end

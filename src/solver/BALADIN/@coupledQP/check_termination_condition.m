function [flag, consensus_residual, logg] = check_termination_condition(obj,~,logg,derivative)
    % check_termination_condition - Test local optimality and consensus.
    %
    %   [flag, consensus_residual, logg] = ...
    %       obj.check_termination_condition(xi, logg, derivative)
    %
    %   derivative(i) stores the residuals evaluated at xi{i}. The caller
    %   passes xi for compatibility. The stored products Ai*xi{i} let the
    %   coordinator check consensus without evaluating the models again.
    %
    %   In BALADIN, error and error_0 are the regional KKT residuals
    %   E_ell^mu and E_ell^0 in (14). The complementarity targets are
    %   mu and zero at the same point. Taking the maximum with the
    %   consensus mismatch gives the global residuals in (15).
    %
    %   flag indicates convergence of the scaled problem. The independent
    %   checks in run_distopf use the original MATPOWER units and limits.
    %
    % See also decoupledNLP.solve_nlp_sqp, iterInfo.serial_summary.

    k           = logg.iter;
    % Column k holds info{i}.iter from each regional SQP solve. Count
    % the most steps taken by any one region in this BALADIN iteration.
    % When all regions skip local Newton steps, the maximum is zero.
    logg.max_local(k) = max(logg.iter_local(:,k));
    % Each row has opposite signs for an owner and its copy. Sum before
    % taking the norm so matching components cancel. Retain the signed
    % vector for the right-hand side of the coordination equations.
    consensus_residual       = sum(horzcat(derivative(:).primal_residual),2)-obj.b;
    logg.primal_residual(k)  = norm(consensus_residual,inf);
    % The historical inf_du column reports the worst regional error.
    % derivative.dual_residual separately stores sigma*(xi-zi).
    logg.dual_residual(k)    = norm(vertcat(derivative.error),inf);
    % The perturbed residual targets s.*kappa = mu and controls when
    % to lower mu. Only the original target s.*kappa = 0 can certify
    % convergence of the OPF itself. Both include voltage consensus.
    logg.barrier_kkt(k) = max(logg.primal_residual(k), logg.dual_residual(k));
    logg.kkt(k) = max(logg.primal_residual(k), norm(vertcat(derivative.error_0),inf));
    flag = logg.kkt(k) <= obj.option.tol && logg.mu(k) <= obj.option.tol;
end

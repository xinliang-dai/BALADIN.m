function obj = post_loop_dataprocessing(obj)
    % post_loop_dataprocessing - Trim an iteration log to evaluated points.
    %
    %   logg = logg.post_loop_dataprocessing()
    %
    %   Use the iteration counter to select columns. A zero residual or
    %   a zero local step count can be a valid observation near convergence.
    %
    % See also iterInfo.serial_summary, run_distributed_algorithm.

    % The last column still holds a regional evaluation when the
    % solver stops at iter_max. Trim only the unused allocation.
    idx = 1:obj.iter;
    obj.X = obj.X(:,idx);
    obj.Y = obj.Y(:,idx);
    obj.Z = obj.Z(:,idx);
    obj.lam = obj.lam(:,idx);
    obj.mu = obj.mu(idx);
    obj.alpha = obj.alpha(idx,:);
    obj.rho = obj.rho(idx);
    obj.global_steplength = obj.global_steplength(idx);
    obj.primal_residual = obj.primal_residual(idx);
    obj.dual_residual = obj.dual_residual(idx);
    obj.kkt = obj.kkt(idx);
    obj.barrier_kkt = obj.barrier_kkt(idx);
    obj.viol_constraint = obj.viol_constraint(idx);
    obj.iter_local = obj.iter_local(:,idx);
    obj.max_local = obj.max_local(idx);

    % Sum over regions even when the log contains one iteration.
    obj.fival = obj.fival(:,idx);
    obj.fval = sum(obj.fival,1);

    % Sum the timed phases only. computing_time also counts
    % convergence tests, iteration logging and loop overhead.
    obj.et.local = obj.et.local(:,idx);
    obj.et.global = obj.et.global(idx);
    obj.et.local_total = sum(obj.et.local(:));
    obj.et.global_total = sum(obj.et.global);
    obj.et.serial = obj.et.local_total + obj.et.global_total;

    % With one worker per region, each iteration waits for its slowest
    % region. The estimate excludes communication and worker overhead.
    slowest = max(obj.et.local,[],1);
    obj.et.parallel_estimate = sum(slowest) + obj.et.global_total;

    obj.combine_steplength = obj.combine_steplength(1:obj.iter-1);
    % This difference spans a coordination step and the following
    % regional solves. A single evaluation gives no such difference.
    for i = 2:obj.iter
        obj.combine_steplength(i-1) = norm(obj.X(:,i-1)-obj.X(:,i),2);
    end
end

function plot_iter_info(logg,flag)
    % plot_iter_info - Inspect step lengths and residuals of a BALADIN run.
    %
    %   logg.plot_iter_info()
    %   logg.plot_iter_info(flag)
    %
    %   Use the full log returned by run_distributed_algorithm. By default
    %   the stopping message uses logg.flag.
    %
    %   At iteration k the regional solves move from Z to X. The outgoing
    %   coordination step moves from X to Y. The change between consecutive
    %   local solutions also includes the next round of regional solves.
    %   The residuals are the inf_pr and inf_du columns of the solver log.
    %
    % See also iterInfo.plot_distance, iterInfo.serial_summary.

    if nargin < 2, flag = logg.flag; end
    if flag == 1
        message = 'Solver converged';
    else
        message = 'Iteration limit reached';
    end
    fprintf('%s at iteration %d. Loop time %.3f s.\n',message,logg.iter,logg.computing_time);

    k = 1:logg.iter;
    figure('Name','BALADIN iterations','NumberTitle','off','Position',[200 200 1000 420]);
    subplot(1,2,1)
    % Compute one regional step norm at a time on large grids.
    local = zeros(size(k));
    for i = k
        local(i) = norm(logg.X(:,i)-logg.Z(:,i),2);
    end
    plot(k,local,'o-','DisplayName','Regional step');
    if logg.iter > 1
        % No outgoing step exists at the final point. The first change
        % between successive X columns ends at iteration 2.
        hold on
        plot(k(1:end-1),logg.global_steplength(1:end-1),'s-', ...
            'DisplayName','Coordination step');
        plot(k(2:end),logg.combine_steplength,'x--','DisplayName','Change in X');
    end
    format_axes(k,'Step length (2-norm)');

    subplot(1,2,2)
    plot(k,logg.primal_residual,'o-','DisplayName','Consensus (inf_pr)');
    hold on
    plot(k,logg.dual_residual,'x--','DisplayName','Regional error at mu (inf_du)');
    format_axes(k,'Residual (infinity norm)');
end

function format_axes(k,label)
    % Keep exact zeros visible on a linear axis. Positive residuals often
    % span several orders of magnitude and are easier to read on a log axis.
    lines = findobj(gca,'Type','line');
    if all(arrayfun(@(line) all(line.YData > 0),lines))
        set(gca,'YScale','log');
    end
    xlim([0 k(end)+1]);
    xlabel('BALADIN iteration');
    ylabel(label);
    legend('Location','best','Interpreter','none');
    grid on
    hold off
end

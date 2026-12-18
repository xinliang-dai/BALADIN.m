function plot_distance(obj,xref,fref,p)
    % plot_distance - Compare the BALADIN iterates with a reference state.
    %
    %   logg.plot_distance(xref)
    %   logg.plot_distance(xref,fref)
    %   logg.plot_distance(xref,fref,p)
    %
    %   Supply xref in stacked regional order, including the voltage copies.
    %   The first two panels compare Y and X with xref using the p-norm.
    %   The default is p = 2. Use logg.plot_distance(xref,[],Inf) for the
    %   maximum component error without a cost comparison.
    %
    %   The third panel shows average regional SQP work and the barrier
    %   parameter. With a reference cost, the fourth panel gives the cost
    %   gap divided by abs(fref), or the absolute gap when fref is zero.
    %
    % See also iterInfo.plot_iter_info, parseDistProblem.run_centralized_opf.

    if nargin < 3, fref = []; end
    if nargin < 4 || isempty(p), p = 2; end
    validateattributes(xref,{'numeric'},{'vector','numel',size(obj.X,1)},mfilename,'xref');
    validateattributes(p,{'numeric'},{'scalar','real','>=',1},mfilename,'p');
    if isempty(fref)
        rows = 1;
        cols = 3;
    else
        validateattributes(fref,{'numeric'},{'real','finite','scalar'},mfilename,'fref');
        rows = 2;
        cols = 2;
    end

    k = 1:obj.iter;
    % Compare one column at a time so that large logs need no additional
    % full state matrices. A row reference must use the same order as X.
    xref = xref(:);
    dx = zeros(size(k));
    dy = zeros(size(k));
    for i = k
        dx(i) = norm(obj.X(:,i)-xref,p);
        dy(i) = norm(obj.Y(:,i)-xref,p);
    end
    figure('Name','BALADIN reference comparison','NumberTitle','off', ...
        'Position',[100 100 1100 380*rows]);
    subplot(rows,cols,1)
    plot_error(k,dy,sprintf('Coordinated Y error (%g-norm)',p));
    subplot(rows,cols,2)
    plot_error(k,dx,sprintf('Regional X error (%g-norm)',p));

    subplot(rows,cols,3)
    yyaxis left
    bar(k,mean(obj.iter_local(:,k),1));
    ylabel('Mean SQP steps per region');
    yyaxis right
    plot(k,obj.mu(k),'o-');
    if all(obj.mu(k)>0), set(gca,'YScale','log'); end
    ylabel('Barrier parameter mu');
    iteration_axis(k);

    if ~isempty(fref)
        % The regional costs belong to X, the point checked for convergence.
        gap = abs(sum(obj.fival(:,k),1)-fref);
        label = 'Absolute cost gap';
        if fref ~= 0
            gap = gap/abs(fref);
            label = 'Relative cost gap';
        end
        subplot(rows,cols,4)
        plot_error(k,gap,label);
    end
end

function plot_error(k,values,label)
    % A linear axis shows exact agreement, including a zero-cost reference.
    plot(k,values,'o-');
    if all(values>0), set(gca,'YScale','log'); end
    ylabel(label);
    iteration_axis(k);
end

function iteration_axis(k)
    xlim([0 k(end)+1]);
    xlabel('BALADIN iteration');
    grid on
end

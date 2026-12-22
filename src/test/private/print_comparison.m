function print_comparison(rows)
% Use the decisions made before rounding. Show MIPS once per network.
fprintf('Start from %s voltages  |  Violation limit %.3g p.u.\n', ...
    rows.start(1),rows.feasibility_tol(1))
fmt = '%-16s %7s %-7s %10s %13s %12s %-17s %9s\n';
fprintf(fmt,'Case','Regions','Solver','Iter/limit','Cost','Viol. (p.u.)','Status','Cost gap')
for i = 1:height(rows)
    name = rows.case_name(i);
    limit = rows.max_iter(i);
    fprintf(fmt,name,num2str(rows.regions(i)),'BALADIN', ...
        iterations(rows.baladin_iterations(i),limit), ...
        number(rows.baladin_cost(i),'%.4f'),number(rows.baladin_viol(i),'%.2e'), ...
        rows.baladin_status(i),number(rows.df(i),'%.2e',''))
    if i == height(rows) || name ~= rows.case_name(i+1)
        fprintf(fmt,name,'-','MIPS',iterations(rows.mips_iterations(i),limit), ...
            number(rows.mips_cost(i),'%.4f'),number(rows.mips_viol(i),'%.2e'), ...
            rows.mips_status(i),'')
    end
end
end

function text = iterations(count,limit)
text = '-';
if isfinite(count), text = sprintf('%d/%d',count,limit); end
end

function text = number(value,format,missing)
if nargin < 3, missing = '-'; end
if isfinite(value)
    text = sprintf(format,value);
else
    text = missing;
end
end

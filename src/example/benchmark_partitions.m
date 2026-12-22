function report = benchmark_partitions(name,counts)
% benchmark_partitions - Test packaged partitions of one MATPOWER case.
%   report = benchmark_partitions('case118');
%   report = benchmark_partitions('case1354pegase',[5 10]);
%
%   Omit counts to test every row of the case CSV. The case voltages,
%   stopping tolerance and final checks are the same as in run_distopf.
%   Keep failed runs in the table so every requested count is accounted for.
%   outcome gives the short result and status keeps the solver message.
%
% See also test_distopf, run_distopf.

if nargin<1, name = 'case118'; end
if nargin<2 || isempty(counts)
    file = MatPowerCasefile.partition_file(name);
    if ~isfile(file)
        error('baladin:region','No saved partitions for %s.',name);
    end
    data = readmatrix(file);
    counts = data(:,1);
end
validateattributes(counts,{'numeric'},{'vector','integer','>=',2});
rows = cell(numel(counts),1);
for i = 1:numel(counts)
    rows{i} = test_count(name,counts(i));
end
report = struct2table(vertcat(rows{:}),'AsArray',true);
end

function row = test_count(name,k)
% A numerical failure may occur before the solver can return an iterate.
row = struct('case_name',string(name),'regions',k,'passed',false, ...
    'tie_lines',NaN,'iterations',NaN,'serial_s',NaN,'parallel_est_s',NaN, ...
    'cost',NaN,'viol_pu',NaN, ...
    'status',"",'outcome',"Numerical failure");
try
    [results, flag] = run_distopf(name,k,struct('print_level',0));
catch err
    if ~strcmp(err.identifier,'baladin:numerical'), rethrow(err); end
    row.status = string(err.message);
    return
end
row.passed = flag;
row.tie_lines = results.baladin.tie_lines;
row.iterations = results.baladin.iterations;
% Both times come from the same sequential run.
row.serial_s = results.et;
row.parallel_est_s = results.baladin.et.parallel_estimate;
row.viol_pu = results.baladin.viol;
row.status = string(results.baladin.message);
if flag
    row.outcome = "Passed";
    row.cost = results.f;
elseif results.baladin.converged
    row.outcome = "Failed check";
else
    row.outcome = "Iteration limit";
end
end

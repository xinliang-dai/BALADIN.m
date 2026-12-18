function [region,ties,row] = partition(casedata,k,seed)
% partition - Divide a MATPOWER case into k regions with KaFFPa.
%
%   [region,ties,row] = KaHIP.partition('case118',5)
%   [region,ties,row] = KaHIP.partition(mpc,10,seed)
%
%   casedata is a MATPOWER case name, file or struct in external order.
%   The optional seed defaults to 0. KaFFPa uses the strong configuration
%   and a 3 percent imbalance setting. No saved assignment is changed.
%   If KaFFPa leaves a region empty, the interface warns and moves one
%   bus from a largest region into each empty region.
%
%   region   Column of labels for run_distopf, in input bus row order.
%   ties     Number of in-service circuits connecting different regions.
%   row      CSV row [k, ties, region(1), ..., region(nb)].
%
% See also KaHIP.network, MatPowerCasefile.read_partition, run_distopf.

if nargin < 3, seed = 0; end
[A,rows,nb] = KaHIP.network(casedata);
check_inputs(k,seed,numel(rows));
k = double(k);
labels = partition_graph(A,k,double(seed));

% The CSV reader requires a positive label on every input row. Use 1
% for excluded buses. run_distopf removes them before splitting the case.
region = ones(nb,1);
region(rows) = labels;
ties = count_ties(A,labels);
row = [k ties region.'];
end

function check_inputs(k,seed,n)
% Each active region must contain a bus. KaFFPa reads a signed int seed.
if ~integer_in_range(k,2,n)
    error('baladin:region','Supply an integer region count between 2 and %d.',n);
end
if ~integer_in_range(seed,0,double(intmax('int32')))
    error('baladin:seed','Supply a nonnegative 32-bit integer seed.');
end
end

function ok = integer_in_range(x,lo,hi)
ok = isnumeric(x) && isscalar(x) && isreal(x) && x>=lo && x<=hi && x==fix(x);
end

function labels = partition_graph(A,k,seed)
% With one bus per region the assignment is unique up to numbering.
% KaFFPa's balance tolerance can otherwise leave some regions empty.
if k==size(A,1)
    labels = (1:k)';
    return
end

% A separate working folder prevents stale output and name collisions.
folder = tempname;
mkdir(folder);
cleanup = onCleanup(@() rmdir(folder,'s'));
input = fullfile(folder,'network.graph');
output = fullfile(folder,'labels.txt');
write_graph(input,A);
run_kaffpa(input,output,k,seed);
labels = read_labels(output,size(A,1),k);
labels = fill_empty_regions(A,labels,k);
end

function write_graph(file,A)
% METIS format 1 stores an integer weight with each neighbor. Each
% undirected edge appears twice in the lists and once in the header.
fid = fopen(file,'wt');
if fid<0, error('baladin:kaffpa','Cannot write %s.',file); end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid,'%d %d 1\n',size(A,1),nnz(A)/2);
for i = 1:size(A,1)
    % A is symmetric. Read a sparse column for the neighbors of bus i.
    [neighbor,~,weight] = find(A(:,i));
    fprintf(fid,'%d %d ',[neighbor weight].');
    fprintf(fid,'\n');
end
end

function run_kaffpa(input,output,k,seed)
% Quote the executable and both paths separately, including paths with spaces.
cmd = sprintf('%s %s --k=%d --seed=%d --preconfiguration=strong --imbalance=3 --output_filename=%s', ...
    quote_path(executable()),quote_path(input),k,seed,quote_path(output));
[status,log] = system(cmd);
% KaFFPa can return zero on an input error. Require a fresh output file.
if status~=0 || ~isfile(output)
    error('baladin:kaffpa',['KaFFPa did not produce an assignment. Build it with ' ...
        'sh src/app/@KaHIP/build_kaffpa.sh or set KAFFPA to the executable path.\n%s'],strtrim(log));
end
end

function file = executable()
% An explicit path takes precedence over the local build and system PATH.
file = getenv('KAFFPA');
if isempty(file)
    file = fullfile(fileparts(mfilename('fullpath')),'kaffpa');
    if ~isfile(file), file = 'kaffpa'; end
end
end

function text = quote_path(file)
% Keep a path with spaces or apostrophes a single POSIX shell argument.
q = char(39);
text = [q strrep(file,q,[q '"' q '"' q]) q];
end

function labels = read_labels(file,n,k)
% KaFFPa numbers blocks from zero. Check every label before shifting it.
labels = readmatrix(file);
if ~isequal(size(labels),[n 1]) || ~all(ismember(labels,0:k-1))
    error('baladin:kaffpa','Expected %d integer bus labels between 0 and %d.',n,k-1);
end
labels = labels + 1;
end

function labels = fill_empty_regions(A,labels,k)
% When k is close to the bus count, the balance bound permits empty
% blocks. Each missing block needs one bus to form a valid OPF region.
sizes = accumarray(labels,1,[k 1]);
empty = find(sizes==0);
if isempty(empty), return; end
warning('baladin:emptyRegion','Filling %d empty KaFFPa regions with one bus each.',numel(empty));
for r = empty.'
    [~,largest] = max(sizes);
    buses = find(labels==largest);
    % Moving the bus with the fewest internal circuits adds the fewest
    % tie lines among the possible single-bus moves from this region.
    [~,i] = min(sum(A(buses,buses),1));
    labels(buses(i)) = r;
    sizes(largest) = sizes(largest)-1;
    sizes(r) = 1;
end
end

function ties = count_ties(A,labels)
% One entry of the upper triangle represents all circuits for that pair.
[i,j,weight] = find(triu(A,1));
ties = sum(weight(labels(i)~=labels(j)));
end

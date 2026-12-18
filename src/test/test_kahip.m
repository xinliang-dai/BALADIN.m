function test_kahip()
% test_kahip - Check the optional KaHIP interface with MATPOWER 8.1.
%   Run test_kahip after installing KaHIP. The saved CSVs stay unchanged.
%
% See also KaHIP.partition, run_distopf, test_baladin.

restore = setup_baladin(); %#ok<NASGU>
check_cut();
check_bus_rows();
check_region_counts();
check_islands();
check_invalid_inputs();
check_solve();
end

function check_solve()
% A fixed seed should reproduce the same partition for a name or struct.
[region,ties,row] = KaHIP.partition('case57',3);
assert(isequal(region,KaHIP.partition(loadcase('case57'),3,0)));
assert(isequal(row,[3 ties region']));
check_csv(row);

% Check that BALADIN uses this assignment. Report convergence separately.
opt = struct('start','case','print_level',0);
[results, flag] = run_distopf('case57',region,opt);
assert(isequal(results.baladin.region,region) && results.baladin.tie_lines==ties);
fprintf('KaHIP checks passed. case57 has %d tie lines, OPF flag = %d.\n',ties,flag);
end

function check_cut()
% Each edge weight counts the parallel circuits between its two buses.
[A,rows,nb] = KaHIP.network('case118');
assert(nb==118 && isequal(rows,(1:nb)') && issparse(A) && issymmetric(A));
[i,j,w] = find(triu(A,1));
assert(numel(w)==179 && sum(w)==186);
% One of the 20 cut edges represents two parallel circuits.
[region,ties] = MatPowerCasefile.read_partition('case118',nb,5);
cut = region(i)~=region(j);
assert(nnz(cut)==20 && sum(w(cut))==ties && ties==21);
end

function check_bus_rows()
% Swap rows 1 and 4, exclude bus 2, open 4-5 and duplicate 1-4.
define_constants;
m = loadcase('case9');
m.bus([1 4],:) = m.bus([4 1],:);
m.bus(2,BUS_TYPE) = NONE;
m.branch(2,BR_STATUS) = 0;
m.branch(end+1,:) = m.branch(1,:);
[A,rows,nb] = KaHIP.network(m);
assert(nb==9 && isequal(rows,[1 3:9]') && isequal(size(A),[8 8]));
assert(A(1,3)==2 && A(1,4)==0 && nnz(A)==14);
[region,ties] = KaHIP.partition(m,2);
assert(region(2)==1 && isequal(unique(region(rows)),[1;2]));
net = splitMPC(ext2int(m));
net = net.assign_bus_area(region(rows));
net = net.split_mpc();
assert(net.Nregion==2 && net.Nconn==ties);

% At the other extreme, each retained bus forms its own region.
[region,ties] = KaHIP.partition(m,numel(rows));
assert(isequal(region(rows),(1:numel(rows))') && ties==8);

must_reject(@() KaHIP.partition(m,nb),'baladin:region');
end

function check_region_counts()
% On this small network KaFFPa can leave empty groups for large k.
state = warning('off','baladin:emptyRegion');
cleanup = onCleanup(@() warning(state));
m = loadcase('case9');
[F_BUS,T_BUS] = idx_brch;
f = m.branch(:,F_BUS);
t = m.branch(:,T_BUS);
for k = 2:9
    [region,ties] = KaHIP.partition(m,k);
    assert(isequal(unique(region),(1:k)'));
    assert(ties==nnz(region(f)~=region(t)));
end
end

function check_islands()
% An isolated bus still has a graph vertex. Only the OPF needs a
% connected network, so retain that check in the solver.
define_constants;
m = loadcase('case9');
m.branch(1,BR_STATUS) = 0;
region = KaHIP.partition(m,2);
assert(numel(region)==9 && isequal(unique(region),[1;2]));
must_reject(@() run_distopf(m,region),'baladin:network');
end

function check_invalid_inputs()
must_reject(@() KaHIP.partition('case9',2.5),'baladin:region');
must_reject(@() KaHIP.partition('case9',2,-1),'baladin:seed');
end

function must_reject(call,id)
try
    call();
catch err
    if ~strcmp(err.identifier,id), rethrow(err); end
    return
end
error('Expected error %s.',id);
end

function check_csv(row)
% Read the generated row through the same loader as the saved partitions.
folder = tempname;
mkdir(folder);
cleanup = onCleanup(@() rmdir(folder,'s'));
file = fullfile(folder,'case57.csv');
writematrix(row,file);
[region,ties] = MatPowerCasefile.read_partition(file,57,3);
assert(isequal(row,[3 ties region']));
end

function [A,rows,nb] = network(casedata)
% network - Form the undirected graph of in-service AC branches.
%
%   [A,rows,nb] = KaHIP.network('case118')
%   A(i,j) counts circuits between input bus rows rows(i) and rows(j).
%   nb includes all input rows, even those that ext2int would remove.
%
% See also KaHIP.partition, loadcase, idx_bus, idx_brch.

if isstring(casedata) && isscalar(casedata), casedata = char(casedata); end
mpc = loadcase(casedata);
[~,~,~,NONE,BUS_I,BUS_TYPE] = idx_bus;
ids = mpc.bus(:,BUS_I);
nb = numel(ids);
rows = find(mpc.bus(:,BUS_TYPE) ~= NONE);
n = numel(rows);

[f,t] = active_branches(mpc.branch,ids,rows);
% Sparse assembly sums parallel circuits, including reversed branch rows.
A = sparse(f,t,1,n,n);
A = A + A.';

% Preserve islands for graph studies. run_distopf separately checks
% that the AC network is connected before solving the OPF.
if n<2
    error('baladin:network','Use a network with at least two in-service buses.');
end
end

function [f,t] = active_branches(branch,ids,rows)
[F_BUS,T_BUS,~,~,~,~,~,~,~,~,BR_STATUS] = idx_brch;
% Map endpoints by bus ID. Input rows need not be sorted or consecutive.
if ~isreal(ids) || any(~isfinite(ids) | ids<1 | ids~=fix(ids)) || numel(unique(ids))~=numel(ids)
    error('baladin:busIDs','Use unique positive integer bus IDs.');
end
[known,ends] = ismember(branch(:,[F_BUS T_BUS]),ids);
if ~all(known(:))
    error('baladin:busIDs','A branch endpoint is missing from the bus table.');
end
status = branch(:,BR_STATUS);
if ~all(ismember(status,[0 1]))
    error('baladin:caseData','Use branch statuses of 0 or 1.');
end

% A zero index here denotes an excluded bus. Self-loops never cross a
% regional boundary.
index = zeros(numel(ids),1);
index(rows) = 1:numel(rows);
f = index(ends(:,1));
t = index(ends(:,2));
on = status==1 & f>0 & t>0 & f~=t;
f = f(on);
t = t(on);
end

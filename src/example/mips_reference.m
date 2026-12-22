function [ref,flag,viol,settings] = mips_reference(name)
% mips_reference - Solve the centralized AC OPF from the same case voltages.
%   [ref,flag,viol] = mips_reference('case118');
%
%   flag requires both MIPS success and a feasible network. viol is the
%   largest per-unit violation for the cases in the partition benchmark.
%   settings records the start and limits shared by the two solvers.
%
% See also runopf, run_distopf, compare_mips_baladin.

mpc = loadcase(char(name));
define_constants;
% Match the reference angle and generator voltage setpoints to the bus data.
mpc.bus(:,VA) = mpc.bus(:,VA) - mpc.bus(mpc.bus(:,BUS_TYPE)==REF,VA);
[~,row] = ismember(mpc.gen(:,GEN_BUS),mpc.bus(:,BUS_I));
mpc.gen(:,VG) = mpc.bus(row,VM);
opt = baladin_options();
if nnz(mpc.bus(:,BUS_TYPE)~=NONE)>1000, opt.max_iter = 500; end
settings = struct('start',"case",'max_iter',opt.max_iter, ...
    'feasibility_tol',opt.feasibility_tol);
mp = mpoption('opf.ac.solver','MIPS','opf.start',2,'opf.use_vg',0, ...
    'out.all',0,'verbose',0,'opf.violation',opt.feasibility_tol, ...
    'mips.linsolver','\','mips.sigma',0.1,'mips.max_it',opt.max_iter, ...
    'mips.feastol',opt.tol, ...
    'mips.gradtol',opt.tol,'mips.costtol',opt.tol,'mips.comptol',opt.tol);
ref = runopf(mpc,mp);
viol = network_violation(ref);
flag = ref.success && isfinite(ref.f) && viol<=opt.feasibility_tol;
end

function viol = network_violation(ref)
% Rebuild the active network from the solved tables, excluding offline rows.
define_constants;
m = ext2int(struct('baseMVA',ref.baseMVA,'bus',ref.bus, ...
    'gen',ref.gen,'branch',ref.branch));
base = m.baseMVA;
V = m.bus(:,VM).*exp(1j*deg2rad(m.bus(:,VA)));
viol = Inf;
if ~all(isfinite([V; m.gen(:,PG); m.gen(:,QG)])), return; end
[Y,Yf,Yt] = makeYbus(m);
balance = V.*conj(Y*V) - makeSbus(base,m.bus,m.gen);
v = [m.bus(:,VMIN)-abs(V); abs(V)-m.bus(:,VMAX)];
g = [m.gen(:,PMIN)-m.gen(:,PG); m.gen(:,PG)-m.gen(:,PMAX); ...
     m.gen(:,QMIN)-m.gen(:,QG); m.gen(:,QG)-m.gen(:,QMAX)];
% Check the apparent power at both ends of every rated line.
Sf = V(m.branch(:,F_BUS)).*conj(Yf*V);
St = V(m.branch(:,T_BUS)).*conj(Yt*V);
on = m.branch(:,RATE_A)>0;
flow = max(abs(Sf(on)),abs(St(on))) - m.branch(on,RATE_A)/base;
viol = max([abs(balance); v; g/base; flow]);
end

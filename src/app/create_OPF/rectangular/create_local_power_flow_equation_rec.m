function pf_eq = create_local_power_flow_equation_rec(U, W, Pg, Qg, Gbus, Bbus, Pd,Qd, Cg, Ccore)
    % create_local_power_flow_equation_rec - Evaluate local bus mismatches.
    %
    %   pf_eq = create_local_power_flow_equation_rec(U, W, Pg, Qg, ...
    %       Gbus, Bbus, Pd, Qd, Cg, Ccore)
    %
    %   U and W are the real and imaginary parts of voltage in p.u.
    %   Cg maps generators to their buses, summing units at the same bus.
    %   Pg and Qg are per-generator columns. Pd and Qd are per-bus
    %   columns. All powers use per unit on the common baseMVA.
    %
    %   The output stacks active mismatches first, then reactive ones.
    %   With Ccore of size Ncore by Nbus, pf_eq has 2*Ncore entries.
    %   Omitting Ccore returns both mismatches for every local bus.
    %
    % See also create_local_jacobian_eq_rec, makeYbus.

    % With I = (Gbus + j Bbus) * (U + j W), the network absorbs
    % S = V .* conj(I) at the buses. Add demand and subtract generation
    % so a feasible injection has zero mismatch. Ybus includes shunts.
    P = W .* (Gbus*W + Bbus*U) + U .* (Gbus*U - Bbus*W) + Pd - Cg*Pg;
    Q = W .* (Gbus*U - Bbus*W) - U .* (Gbus*W + Bbus*U) + Qd - Cg*Qg;
    % A boundary current depends on the neighboring voltage copies.
    % Select owned rows only after forming currents with all voltages.
    if nargin>9
        pf_eq = vertcat(Ccore*P,Ccore*Q);
    else
        pf_eq = vertcat(P,Q);
    end
end

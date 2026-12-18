function mpc = calc_branch_flow(mpc)
    % calc_branch_flow - Evaluate both ends of each branch from bus voltages.
    %
    %   mpc = mpc.calc_branch_flow()
    %
    %   The parent case uses consecutive internal bus numbers. The returned
    %   branch matrix includes PF, QF, PT and QT in MW and MVAr.
    %   For a line from i to j the two injections in per unit are
    %     Sf = V(i) * conj(If)     and     St = V(j) * conj(It)
    %   where If and It are the corresponding rows of Yf*V and Yt*V.
    %
    % See also makeYbus, idx_brch, parseDistProblem.solution_back_to_mpc.

    [~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, VM, VA] = idx_bus;
    [F_BUS, T_BUS, ~, ~, ~, ~, ~, ~, ~, ~, ~, PF, QF, PT, QT] = idx_brch;
    % MATPOWER stores VA in degrees and VM in per unit. Convert once to
    % a complex phasor for each bus, ordered by internal bus number.
    Vang = mpc.bus(:,VA)*pi/180;
    Vmag = mpc.bus(:,VM);
    V = Vmag .* exp(1j * Vang);

    % The nodal matrix combines parallel lines. The terminal matrices keep
    % one row per branch, including its tap, phase shift and line charging.
    [~, Yf, Yt] = makeYbus(mpc);
    from_bus = mpc.branch(:,F_BUS);
    to_bus = mpc.branch(:,T_BUS);

    % Both powers are positive *into* the line. The sum of their real
    % parts is its active loss. Multiplying by baseMVA restores MW/MVAr.
    Sf = V(from_bus) .* conj(Yf * V);
    St = V(to_bus) .* conj(Yt * V);
    mpc.branch(:,[PF QF PT QT]) = [real(Sf) imag(Sf) real(St) imag(St)] * mpc.baseMVA;
end

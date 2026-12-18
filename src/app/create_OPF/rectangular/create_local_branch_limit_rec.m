function [h,power] = create_local_branch_limit_rec(U, W, Fmax, Gf, Bf, Gt, Bt, from_bus,to_bus)
    % create_local_branch_limit_rec - Check both ends of each rated line.
    %
    %   [h, power] = create_local_branch_limit_rec(U, W, Fmax, Gf, Bf, ...
    %       Gt, Bt, from_bus, to_bus)
    %
    %   U and W give the rectangular bus voltages. Fmax is RATE_A in
    %   per unit, with zero denoting an unlimited branch. Branch rows
    %   must follow the ordering used by MATPOWER's makeYbus.
    %   Gf + j Bf and Gt + j Bt map bus voltages to terminal currents.
    %   from_bus and to_bus index the two local voltages per branch.
    %
    %   h stacks |Sij|^2 - Fmax^2 then |Sji|^2 - Fmax^2 for rated rows
    %   only. A feasible point has h <= 0. The optional output power
    %   stacks [pij; qij; pji; qji] in p.u. for every branch.
    %
    % See also create_local_derivative_bl_rec, makeYbus.

    % At the from end, Sij = Vi .* conj(Yf * V). Each row of Yf maps
    % the full voltage vector to the current entering that end.
    pij = W(from_bus) .* (Gf*W + Bf*U) + U(from_bus) .* (Gf*U - Bf*W);
    qij = W(from_bus) .* (Gf*U - Bf*W) - U(from_bus) .* (Gf*W + Bf*U);
    % At the to end use Vj and Yt. Losses, charging and transformer
    % taps can make the two apparent power magnitudes different.
    pji = W(to_bus) .* (Gt*W + Bt*U) + U(to_bus) .* (Gt*U - Bt*W);
    qji = W(to_bus) .* (Gt*U - Bt*W) - U(to_bus) .* (Gt*W + Bt*U);
    % Omit unrated rows. Squaring |S| <= Fmax preserves the inequality
    % while avoiding the derivative of a square root at zero flow.
    idx_limit = find(Fmax);
    Sij = pij(idx_limit).^2 + qij(idx_limit).^2 - Fmax(idx_limit).^2;
    Sji = pji(idx_limit).^2 + qji(idx_limit).^2 - Fmax(idx_limit).^2;
    % The derivative routine reads the multipliers in this order.
    h   = vertcat(Sij, Sji);
    if nargout>1
        % Keep all branch rows here, including those with no rating.
        % The Jacobian uses the original row indices to select flows.
        power = vertcat(pij,qij,pji,qji);
    end
end

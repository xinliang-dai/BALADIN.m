classdef localDerivative
    % localDerivative - Store one region's derivatives and Newton responses.
    %
    %   sens = localDerivative
    %
    %   solve_nlp_sqp fills this value object at the last local point x.
    %   Its Je and Ji differentiate the scaled rows e(x) = 0 and
    %   c(x) + s = 0 with respect to x. The proximal penalty acts only
    %   during the local solve. The coordination equations use the
    %   derivatives of the original scaled Lagrangian.
    %
    %   The serial solver first eliminates ds and dlam_iq in solve_nlp_sqp.
    %   Then condensing_derivatives eliminates dx and dlam_eq, leaving one
    %   shared system for the consensus multiplier increment dlam. Given
    %   the populated sens from solve_nlp_sqp, retain both outputs to
    %   recover all four directions.
    %
    %     [sens_global,sens] = sens.condensing_derivatives(0,mu);
    %     % After the coordinator computes dlam for all regions
    %     [dx,ds,dlam_eq,dlam_iq] = sens.recovery_from_dual_condensed(dlam,mu);
    %
    % See also decoupledNLP.solve_nlp_sqp, run_distributed_algorithm.

    properties
        % Local equations after eliminating the inequality directions.
        Hess    % Lagrangian Hessian plus Ji'*diag(lam_iq./s)*Ji
        grad    % Stationarity residual at zero complementarity target
        grad_mu % Coefficient Ji'*(1./s) of mu in that residual
        Je      % Neq-by-Nx equality Jacobian
        Ji      % Niq-by-Nx inequality Jacobian, Niq = numel(s)
        bs      % Right-hand side -c(x) - s for slack recovery
        blam    % -lam_iq + mu./s at the local barrier target
        Alam    % -diag(lam_iq./s) in dlam_iq = Alam*ds + blam

        gval    % Values e(x) of the equality rows for coordination
        primal_residual  % A*x, one region's contribution to consensus
        dual_residual    % Weighted displacement sigma*(x-z)
        A                % Nlam-by-Nx regional consensus block

        Nx      % Regional state dimension
        Nlam    % Number of consensus rows across all regions
        Neq     % Number of regional equalities

        % Contributions to the shared equation for dlam.
        Bbar    % Nlam-by-Nlam coefficient of dlam in A*dx
        hbar    % Constant part of A*dx at the chosen target
        hbar_mu % Coefficient of mu when the target is left open

        % Columns of linear solves retained in the region for recovery.
        invHbar_Abar     % Hbar \ Abar' in global multiplier order
        invHbar_g        % Hbar \ gx
        invHbar_gmu      % Hbar \ gx_mu
        Abar             % [A, zeros(Nlam,Neq)] acts on [dx; dlam_eq]

        % Regional iterates and multipliers used in recovery.
        lam_eq  % Local equality multipliers
        lam_iq  % Positive inequality multipliers paired with s
        s       % Positive slacks, one for each row of Ji

        % Local KKT errors before adding the consensus mismatch.
        error   % Includes the residual s.*lam_iq - mu
        error_0 % Includes the residual s.*lam_iq
    end
    methods
        function [sens_global,sens] = condensing_derivatives(sens,~,mu)
            % condensing_derivatives - Eliminate local steps before coordination.
            %
            %   [sens_global,sens] = sens.condensing_derivatives(0,mu)
            %   [sens_global,sens] = sens.condensing_derivatives(0)
            %
            %   For each region the reduced Newton equations are
            %
            %     Hbar = [Hess, Je'; Je, 0]
            %     Hbar * [dx; dlam_eq] = -(gx + mu*gx_mu + Abar'*dlam).
            %
            %   Here gx = [grad; gval] and gx_mu = [grad_mu; 0]. The
            %   local stationarity residual already includes A'*lam_cons,
            %   so dlam is the increment in the shared multiplier.
            %
            %   Supply mu to combine the two residuals before solving.
            %   Omit it to retain separate responses for a later choice
            %   of target. Keep the first input zero for compatibility.
            %
            %   sens_global contains the projected terms for the shared
            %   equation. The second output keeps the solved columns.
            %
            % See also localDerivative.recovery_from_dual_condensed.

            sens_global = localDerivative;
            % Consensus acts only on x. Append zero columns for the local
            % equality multipliers so Abar can act on the full KKT vector.
            sens.Abar = [sens.A, sparse(sens.Nlam,sens.Neq)];
            gx  = [sens.grad;...
                   sens.gval];
            gx_mu = [sens.grad_mu;...
                    sparse(sens.Neq,1)];
            % The serial coordinator has already selected the next mu.
            % Combine the two columns before the solve to reduce
            % cancellation when a slack is small. Retain a zero second
            % column so both calling forms use the same recovery indices.
            if nargin >= 3
                gx = gx + mu * gx_mu;
                gx_mu = sparse(size(gx,1),1);
            end
            % A shared row that involves two other regions has zero
            % response here. C_row selects just the Nnz_row incident
            % equations. The solve then has Nx + Neq rows and 2 + Nnz_row
            % columns, even when the network has many more consensus rows.
            nz_row = find(sum(abs(sens.Abar),2));
            Nnz_row = numel(nz_row);
            C_row   = sparse(1:Nnz_row,nz_row,ones(Nnz_row,1),Nnz_row,sens.Nlam);
            % Solve all columns together. The minus sign enters when
            % projecting and recovering the Newton directions.
            Hbar = [sens.Hess, sens.Je'; sens.Je, sparse(sens.Neq,sens.Neq)];
            rhs = localDerivative.solve_scaled(Hbar, [gx,gx_mu,(C_row*sens.Abar)']);
            % The invHbar_* fields store solutions of linear systems.
            % Multiplication on the right by C_row restores one column
            % per global multiplier, filling the omitted columns with zeros.
            idx  = 1:sens.Nx;
            sens.invHbar_g    = sparse(rhs(:,1));
            sens.invHbar_gmu  = sparse(rhs(:,2));
            sens.invHbar_Abar = sparse(rhs(:,3:end))*C_row;
            % Project only the dx rows because Abar has a zero block on
            % dlam_eq. The contribution of this region is
            %   A*dx = Bbar*dlam + hbar + mu*hbar_mu.
            % In (6), W_ell is Bbar and h_ell also includes A*x. With
            % the serial target folded into gx, hbar_mu is zero.
            % With r = sum_i A_i*x_i - b, the equation for dlam is
            %   -sum_i Bbar_i * dlam = r + sum_i (hbar_i + mu*hbar_mu_i).
            sens_global.Bbar    = -sens.A*sens.invHbar_Abar(idx,:);
            sens_global.hbar    = -sens.A*sens.invHbar_g(idx);
            sens_global.hbar_mu = -sens.A*sens.invHbar_gmu(idx);
            sens_global.error   = sens.error;
            sens_global.error_0 = sens.error_0;
            sens_global.primal_residual = sens.primal_residual;
            sens_global.dual_residual = sens.dual_residual;
        end

        function [dx,ds,dlam_eq,dlam_iq] = recovery_from_dual_condensed(sens,dlam,mu)
            % recovery_from_dual_condensed - Recover the regional Newton step.
            %
            %   [dx,ds,dlam_eq,dlam_iq] = sens.recovery_from_dual_condensed(dlam,mu)
            %
            %   Use the second output of condensing_derivatives and the
            %   shared Nlam-by-1 increment dlam. If mu was supplied at
            %   condensation, pass that same target here. These directions
            %   are computed before the fraction-to-boundary step.
            %
            % See also localDerivative.condensing_derivatives, fraction2boundary.

            % Reuse all solved columns. When mu was already included in
            % gx, invHbar_gmu is zero and the last term vanishes.
            sens.Nx = size(sens.Ji,2);
            dxdlam  = - sens.invHbar_Abar *dlam - sens.invHbar_g - sens.invHbar_gmu*mu;
            dx      = dxdlam(1:sens.Nx);
            % Keep a 0-by-1 multiplier column if this region has no
            % equality rows, even when its primal state is a scalar.
            dlam_eq = dxdlam(sens.Nx+1:end,1);
            % Undo the elimination used in solve_nlp_sqp. First solve
            %   Ji*dx + ds = -c(x) - s,
            % then enforce linearized complementarity componentwise
            %   s.*dlam_iq + lam_iq.*ds = mu - s.*lam_iq.
            % If the coordinator lowered mu, the old local target in
            % blam no longer applies. Use the stored positive s and lam_iq.
            ds      = sens.bs - sens.Ji*dx;
            if ~isempty(sens.s) && ~isempty(sens.lam_iq)
                dlam_iq = -sens.lam_iq + (mu - sens.lam_iq.*ds)./sens.s;
            else
                dlam_iq = sens.Alam *ds + sens.blam;
            end
        end
    end

    methods (Static)
        function x = solve_scaled(K, rhs)
            % solve_scaled - Solve a symmetric Newton system by backslash.
            %
            %   x = localDerivative.solve_scaled(K,rhs)
            %   K is square. Each column of rhs gives one column of x.
            %
            %   Near an active limit, lam_iq./s can become very large.
            %   Choose D from the largest entry in each row and solve
            %   (D*K*D)*y = D*rhs. Scaling both sides preserves symmetry,
            %   and x = D*y solves the original equations without a shift.

            % A zero row has no scale and implies a singular system.
            n = size(K,1);
            row = full(max(abs(K),[],2));
            if any(~isfinite(row) | row == 0)
                error('baladin:numerical', 'Degenerate Newton system. Check the case and partition.');
            end
            D = spdiags(1./sqrt(row),0,n,n);
            x = D * ((D*K*D) \ (D*rhs));
            if any(~isfinite(nonzeros(x)))
                error('baladin:numerical', 'Newton solve failed. Check the case and partition.');
            end
        end
    end
end

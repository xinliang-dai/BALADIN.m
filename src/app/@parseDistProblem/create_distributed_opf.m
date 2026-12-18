function [f, noncon, lbx, ubx, x0, lbg, ubg, AAi, b, sigma, lam0, entries_pf, sens] = create_distributed_opf(obj, volt_type)
    % create_distributed_opf - Assemble the regional AC OPF subproblems.
    %
    %   [f, noncon, lbx, ubx, x0, lbg, ubg, AAi, b, sigma, lam0, ...
    %       entries_pf, sens] = obj.create_distributed_opf('rectangular')
    %
    %   Each cell i describes region i. Its state x consists of real and
    %   imaginary voltages, then active and reactive generation in p.u.
    %
    %     f{i}(x)          Cost of the generators owned by region i
    %     noncon{i}(x)     Constraint values bounded by lbg{i} and ubg{i}
    %     lbx{i}, ubx{i}   State bounds, with starting point x0{i}
    %     AAi{i}           Local columns of the global consensus matrix
    %     sigma{i}         Diagonal of the local proximal weighting matrix
    %     entries_pf{i}    Indices of the four blocks of x
    %     sens{i}(x,lam)   Cost gradient, constraint Jacobian and Hessian
    %                      of f{i}(x) + lam' * noncon{i}(x)
    %
    %   b and lam0 are the common consensus target and initial multipliers.
    %   Each entry of lam belongs to a local constraint row. lam0 instead
    %   has one entry for each row of the shared voltage equations.
    %
    %   model = obj.create_distributed_opf('rectangular') stores the
    %   callbacks, bounds, y0, Ai, lam0 and state lengths Nxi in model.
    %   Request twelve outputs to inspect sigma and entries_pf. The
    %   thirteenth output adds the analytical callbacks to that list.
    %
    %   Omitting the coordinate argument selects the rectangular model.
    %
    % See also parseDistProblem.create_local_opf_rec, localFuns.

    [f, sens, noncon, lbx, ubx, x0, lbg, ubg, sigma, entries_pf] ...
        = deal(cell(obj.Nregion,1));
    if nargin > 1 && ~strcmp(volt_type,'rectangular')
        error('baladin:coordinates','Expected ''rectangular''.');
    end
    % Append sens after the existing twelve outputs so value-only
    % callers can still build models with their own derivative scheme.
    for i = 1:obj.Nregion
        if nargout >= 13 || nargout == 1
            [f{i}, noncon{i}, lbx{i}, ubx{i}, x0{i}, lbg{i}, ubg{i}, ...
                sigma{i}, entries_pf{i}, sens{i}] = obj.create_local_opf_rec(i,obj.weight);
        else
            [f{i}, noncon{i}, lbx{i}, ubx{i}, x0{i}, lbg{i}, ubg{i}, ...
                sigma{i}, entries_pf{i}] = obj.create_local_opf_rec(i,obj.weight);
        end
    end
    % The shared equations are homogeneous. Each row compares a core
    % voltage component (+1) against the same component of a copy (-1).
    AAi   =  obj.create_local_consensus_matrix('OPF');
    b     =  zeros(size(AAi{1},1),1);
    lam0  =  b;
    if nargout<2
        [obj.objective, obj.sens, obj.lby, obj.uby, obj.y0] = deal(f, sens, lbx, ubx, x0);
        [obj.noncon, obj.lbg, obj.ubg, obj.lam0] = deal(noncon, lbg, ubg, lam0);
        obj.Ai = AAi;
        obj.Nxi = cellfun(@numel,x0);
        f = obj;
    end
end

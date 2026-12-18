classdef localFuns
    % localFuns - Store one region's objective, constraints and derivatives.
    %
    %   fun = localFuns(f, lbx, ubx, con, lbcon, ubcon, sens)
    %
    %   The local problem minimizes f(x) subject to lbx <= x <= ubx
    %   and lbcon <= con(x) <= ubcon. The consensus matrix is stored
    %   separately in decoupledNLP so these callbacks need only local data.
    %
    %   For the original model, [g,J,H] = fun.sens(x,lambda) returns
    %   the cost gradient, the Jacobian of con and the Hessian of
    %   f(x) + lambda' * con(x). Each entry of lambda corresponds to
    %   one row of con(x), including rows with two finite bounds.
    %   Variable bounds and consensus have separate multipliers.
    %
    %   The MATLAB blocks [U; W; Pg; Qg] correspond to (u,w,p^g,q^g)
    %   in the paper. Pg and Qg contain one entry per generator.
    %   For region i in test_9_rec, evaluate the original model with
    %     fun = localFuns(fi{i},lbx{i},ubx{i},con{i},lbc{i},ubc{i},sens{i});
    %     [cost,viol] = fun.evaluate_trial_point(x0{i});
    %
    %   decoupledNLP keeps a second localFuns object for the transformed
    %   model. Its f(x,s,mu) and con(x,s) take slacks explicitly.
    %
    % See also decoupledNLP.build_barrier_functions, initialALADIN.

    properties
        f                  % Objective function handle
        lbx                % Lower bounds on the local state
        ubx                % Upper bounds on the local state
        con                % Function returning the local constraint column
        lbcon              % Lower bounds in the same order as con(x)
        ubcon              % Upper bounds in the same order as con(x)
        sens               % Derivative callback
    end

    methods
        function obj = localFuns(varargin)
            % localFuns - Bind positional inputs to their named callbacks.
            %   Empty construction allows preallocation of a region array.
            if nargin>0
                % Extra class properties must not change the calling order.
                names = {'f','lbx','ubx','con','lbcon','ubcon','sens'};
                for i = 1:nargin
                    obj.(names{i}) = varargin{i};
                end
            end
        end

        function [fval,constr_viol,Neq,Nineq] = evaluate_trial_point(obj,x,p)
            % evaluate_trial_point - Check raw bounds before scaling.
            %   [fval,constr_viol,Neq,Nineq] = fun.evaluate_trial_point(x,p)
            %   Compute the p-norm of the positive violations separately
            %   for x and con(x), then return the larger of the two norms.
            %   The default infinity norm reports the largest single
            %   violation of any variable or constraint bound.
            %   Neq and Nineq count rows of con(x) only.
            if nargin<3
                p = inf;
            end
            % Evaluate the physical cost and constraints at the same x.
            [fval, cval] = obj.evaluate_nonlinear_func(x);
            constr_viol = max(evaluate_inequality_violation(x,obj.lbx,obj.ubx,p),...
                  evaluate_inequality_violation(cval,obj.lbcon,obj.ubcon,p));
            if nargout>2
                % Count original rows here. A two-sided row still counts
                % once, as does a row without a finite bound. The barrier
                % builder expands or drops rows after evaluating the raw J.
                Neq   = sum(isfinite(obj.lbcon) & obj.lbcon == obj.ubcon);
                Nineq = numel(cval)-Neq;
            end
        end

        function [f_val, cval] = evaluate_nonlinear_func(obj,x)
            % evaluate_nonlinear_func - Evaluate f and, if requested, con.
            f_val = obj.f(x);
            if nargout>1
                if ~isempty(obj.con)
                    cval = obj.con(x);
                else
                    cval = [];
                end
            end
        end
    end
end

function viol_norm = evaluate_inequality_violation(xval, lbx, ubx,p)
    % The same test handles equalities. For lbx == ubx, one of these
    % signed differences is exactly the absolute equality residual.
    violation      = vertcat(lbx-xval, xval-ubx);
    viol_norm      = norm(violation(violation>0),p);
end

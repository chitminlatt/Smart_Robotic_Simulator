function Rotary_Knobs_2Axis_Robot_Simulator
    % 2-Axis Robot Arm Simulator with Base Rotation, IK, Target, Recording
    
    % --- Parameters ---
    L1 = 100;
    L2 = 75;
    theta1 = 0;
    theta2 = 0;
    baseAngle = 0;
    recording = false;
    v = VideoWriter('robot_sim_2axis', 'MPEG-4');
    v.FrameRate = 1;
    targetPt = [];

    % --- Create UIFigure ---
    fig = uifigure('Name', '2-Axis Robot Simulator', 'Position', [100, 100, 750, 550]);

    % === Knobs and Displays ===
    knob0 = uiknob(fig, 'continuous', ...
        'Position', [50, 50, 60, 60], ...
        'Limits', [-180, 180], ...
        'Value', baseAngle, ...
        'ValueChangedFcn', @(src, event) updateArm());
    uilabel(fig, 'Position', [30, 120, 130, 22], 'Text', 'Base Angle (deg):', 'FontWeight', 'bold');
    baseDisp = uieditfield(fig, 'text', 'Position', [50, 140, 60, 22], ...
        'Editable', 'off', 'Value', sprintf('%.1f', baseAngle));

    knob1 = uiknob(fig, 'continuous', ...
        'Position', [150, 50, 60, 60], ...
        'Limits', [-90, 90], ...
        'Value', theta1, ...
        'ValueChangedFcn', @(src, event) updateArm());
    uilabel(fig, 'Position', [130, 120, 130, 22], 'Text', 'Joint 1 Angle (deg):', 'FontWeight', 'bold');
    angleDisplay1 = uieditfield(fig, 'text', 'Position', [150, 140, 60, 22], ...
        'Editable', 'off', 'Value', sprintf('%.1f', theta1));

    knob2 = uiknob(fig, 'continuous', ...
        'Position', [250, 50, 60, 60], ...
        'Limits', [-90, 90], ...
        'Value', theta2, ...
        'ValueChangedFcn', @(src, event) updateArm());
    uilabel(fig, 'Position', [230, 120, 130, 22], 'Text', 'Joint 2 Angle (deg):', 'FontWeight', 'bold');
    angleDisplay2 = uieditfield(fig, 'text', 'Position', [250, 140, 60, 22], ...
        'Editable', 'off', 'Value', sprintf('%.1f', theta2));

    % --- End Effector Live Display ---
    uilabel(fig, 'Position', [330, 120, 130, 22], 'Text', 'End Effector (X,Y):', 'FontWeight', 'bold');
    xField = uieditfield(fig, 'text', 'Position', [460, 120, 80, 22], 'Editable', 'off', 'Value', '0.0');
    yField = uieditfield(fig, 'text', 'Position', [550, 120, 80, 22], 'Editable', 'off', 'Value', '0.0');


    % --- IK Input Fields ---
    targetX = uieditfield(fig, 'numeric', ...
        'Position', [320, 20, 60, 22], ...
        'Placeholder', 'X', ...
        'AllowEmpty', true, ...
        'Value', []);  % initialize with NaN

    targetY = uieditfield(fig, 'numeric', ...
        'Position', [390, 20, 60, 22], ...
        'Placeholder', 'Y', ...
        'AllowEmpty', true, ...
        'Value', []);  % initialize with NaN
    
    uibutton(fig, 'Text', 'Go To XY', 'Position', [460, 20, 80, 22], ...
        'ButtonPushedFcn', @(src, event) moveToXY());
    uibutton(fig, 'Text', 'Play', 'Position', [560, 20, 60, 22], ...
        'ButtonPushedFcn', @(src, event) startRecording());
    uibutton(fig, 'Text', 'Pause', 'Position', [630, 20, 60, 22], ...
        'ButtonPushedFcn', @(src, event) stopRecording());

    % --- Axes for Plotting ---
    ax = uiaxes(fig, 'Position', [50, 180, 650, 350]);
    axis(ax, [-200 200 -200 200]);
    axis(ax, 'equal'); grid(ax, 'on');
    title(ax, '2-Axis Robot Arm with Base Rotation');

    updateArm();  % Initial drawing

    % === Nested Functions ===

    function updateArm()
        theta0 = deg2rad(knob0.Value); % Base angle
        theta1 = deg2rad(knob1.Value);
        theta2 = deg2rad(knob2.Value);

        baseDisp.Value = sprintf('%.1f', knob0.Value);
        angleDisplay1.Value = sprintf('%.1f', knob1.Value);
        angleDisplay2.Value = sprintf('%.1f', knob2.Value);

        % FK in local frame
        x1 = L1 * cos(theta1); y1 = L1 * sin(theta1);
        x2 = x1 + L2 * cos(theta1 + theta2);
        y2 = y1 + L2 * sin(theta1 + theta2);

        % Rotate to global frame
        R = [cos(theta0), -sin(theta0); sin(theta0), cos(theta0)];
        p1 = R * [x1; y1];
        p2 = R * [x2; y2];

        % Update EE position
        xField.Value = sprintf('%.1f', p2(1));
        yField.Value = sprintf('%.1f', p2(2));

        % Plot
        cla(ax); hold(ax, 'on');
        plot(ax, [0, p1(1), p2(1)], [0, p1(2), p2(2)], 'o-', 'LineWidth', 3, 'MarkerSize', 10);
        text(ax, p2(1), p2(2), sprintf('End Effector (%.1f, %.1f)', p2(1), p2(2)), 'Color', 'b', 'FontSize', 12);

        % Target visualization
        if ~isempty(targetPt)
            plot(ax, targetPt(1), targetPt(2), 'rx', 'MarkerSize', 10, 'LineWidth', 2);
            plot(ax, [p2(1), targetPt(1)], [p2(2), targetPt(2)], '--', 'LineWidth', 1);
            err = hypot(targetPt(1) - p2(1), targetPt(2) - p2(2));
            text(ax, targetPt(1), targetPt(2), ...
                sprintf('Target (%.1f, %.1f) | Error = %.2f', targetPt(1), targetPt(2), err), ...
                'Color', 'r', 'FontSize', 11);
        end
        hold(ax, 'off');

        if recording
            frame = getframe(ax);
            img = frame2im(frame);
            writeVideo(v, img);
        end
    end

    function moveToXY()
        x = targetX.Value;
        y = targetY.Value;

        if isempty(x) || isempty(y)
            uialert(fig, 'Please enter valid numeric X and Y values.', 'Missing Input');
            return;
        end
        
     


        % Store target
        targetPt = [x, y];

       
        % Rotate target to base frame
        theta0 = deg2rad(knob0.Value);
        R0 = [cos(theta0), sin(theta0); -sin(theta0), cos(theta0)];
        ptLocal = R0 * [x; y];
        xp = ptLocal(1); yp = ptLocal(2);

        % Reachability check
        r = hypot(xp, yp);
        if r > (L1 + L2) || r < abs(L1 - L2)
            uialert(fig, 'Target out of reach!', 'Error');
            return;
        end

        % Inverse Kinematics
        cos_theta2 = (xp^2 + yp^2 - L1^2 - L2^2) / (2 * L1 * L2);
        cos_theta2 = min(max(cos_theta2, -1), 1);
        theta2_sol = acos(cos_theta2);
        k1 = L1 + L2 * cos(theta2_sol);
        k2 = L2 * sin(theta2_sol);
        theta1_sol = atan2(yp, xp) - atan2(k2, k1);

        %  Clamp and update knobs
        knob1.Value = max(min(rad2deg(theta1_sol), knob1.Limits(2)), knob1.Limits(1));
        knob2.Value = max(min(rad2deg(theta2_sol), knob2.Limits(2)), knob2.Limits(1));

        updateArm();
    end

    function startRecording()
        if ~recording
            recording = true; open(v);
        end
    end

    function stopRecording()
        if recording
            recording = false;
            if isvalid(v), close(v); end
        end
    end
end

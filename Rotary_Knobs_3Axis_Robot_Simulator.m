function Rotary_Knobs_3Axis_Robot_Simulator
    % 3-Axis 3D Robot Arm with GUI, IK, 1080p recording, base-aware IK,
    

    % --- Robot Parameters ---
    L1 = 60;
    L2 = 80;
    theta1 = 0; theta2 = 0; theta3 = 0;  
    recording = false;

    % --- Set output folder & file (Desktop\RobotVideos) ---
    outDir  = fullfile(getenv('USERPROFILE'),'Desktop','RobotVideos');
    if ~exist(outDir,'dir'), mkdir(outDir); end
    outFile = fullfile(outDir,'robot_sim_3axis_1080p.mp4');

    % --- Video (1080p) ---
    try
        v = VideoWriter(outFile,'MPEG-4');
        v.FrameRate = 30;
        v.Quality   = 100;
    catch ME
        error('Could not create video file: %s', ME.message);
    end

    % --- UIFigure ---
    fig = uifigure('Name','3-Axis 3D Robot Arm','Position',[100, 100, 1000, 600]);
    
   
    % --- 3D Axes ---
    ax = uiaxes(fig,'Position',[250, 140, 700, 420]);
    grid(ax,'on'); xlabel(ax,'X'); ylabel(ax,'Y'); zlabel(ax,'Z');
    title(ax,'3-Axis 3D Robot Arm');
    view(ax,[135 30]);
    axis(ax,[-100, 100, -100, 100, 0, 100]);

    % --- Top-Down (XY) Axes for Q19 ---
    axTop = uiaxes(fig,'Position',[720, 160, 220, 150]);   % small panel on the right
    title(axTop,'Top-Down (XY)');
    xlabel(axTop,'X'); ylabel(axTop,'Y');
    axis(axTop,[-100 100 -100 100]); 
    axis(axTop,'equal');
    grid(axTop,'on');
    
  
  

    % === Q20: Pen plot state ===  (place after ax & axTop are created)
    penDown = false;    % start with pen up
   
    pathX = []; pathY = []; pathZ = [];

    


    % --- Elbow Knob + Display ---
    elbowKnob = uiknob(fig,'continuous','Position',[50, 450, 60, 60], ...
        'Limits',[-90, 90],'Value',theta3,'ValueChangedFcn',@(src, event) updateArm());
    uilabel(fig,'Position',[30, 515, 100, 20],'Text','Elbow (deg):','FontWeight','bold');
    elbowAngle = uieditfield(fig,'numeric','Position',[130, 515, 60, 22], ...
        'Editable','off','Value',theta3);

    % --- Shoulder Knob + Display ---
    shoulderKnob = uiknob(fig,'continuous','Position',[50, 330, 60, 60], ...
        'Limits',[-90, 90],'Value',theta2,'ValueChangedFcn',@(src, event) updateArm());
    uilabel(fig,'Position',[30, 395, 100, 20],'Text','Shoulder (deg):','FontWeight','bold');
    shoulderAngle = uieditfield(fig,'numeric','Position',[130, 395, 60, 22], ...
        'Editable','off','Value',theta2);

    % --- Base Knob + Display ---
    baseKnob = uiknob(fig,'continuous','Position',[50, 210, 60, 60], ...
        'Limits',[-180, 180],'Value',theta1,'ValueChangedFcn',@(src, event) updateArm());
    uilabel(fig,'Position',[30, 275, 100, 20],'Text','Base (deg):','FontWeight','bold');
    baseAngle = uieditfield(fig,'numeric','Position',[130, 275, 60, 22], ...
        'Editable','off','Value',theta1);

    % === Q16: Manual angle entry fields (deg) ===
    uilabel(fig,'Position',[210,275,60,22],'Text','Base θ0');
    baseEdit = uieditfield(fig,'numeric','Position',[270,275,60,22], ...
        'Limits',baseKnob.Limits,'RoundFractionalValues','off', ...
        'Value',baseKnob.Value,'ValueChangedFcn',@(s,e) setAnglesFromFields());

    uilabel(fig,'Position',[210,395,80,22],'Text','Shoulder θ1');
    shEdit = uieditfield(fig,'numeric','Position',[270,395,60,22], ...
        'Limits',shoulderKnob.Limits,'RoundFractionalValues','off', ...
        'Value',shoulderKnob.Value,'ValueChangedFcn',@(s,e) setAnglesFromFields());

    uilabel(fig,'Position',[210,515,60,22],'Text','Elbow θ2');
    elEdit = uieditfield(fig,'numeric','Position',[270,515,60,22], ...
        'Limits',elbowKnob.Limits,'RoundFractionalValues','off', ...
        'Value',elbowKnob.Value,'ValueChangedFcn',@(s,e) setAnglesFromFields());

    % --- XYZ Input + Go Button ---
    uilabel(fig,'Position',[300, 50, 20, 20],'Text','X:');
    xField = uieditfield(fig,'numeric','Position',[320, 50, 60, 22],'Value',87);
    uilabel(fig,'Position',[390, 50, 20, 20],'Text','Y:');
    yField = uieditfield(fig,'numeric','Position',[410, 50, 60, 22],'Value',-80);
    uilabel(fig,'Position',[480, 50, 20, 20],'Text','Z:');
    zField = uieditfield(fig,'numeric','Position',[500, 50, 60, 22],'Value',80);

    uibutton(fig,'Text','Go to XYZ','Position',[580, 50, 80, 22], ...
        'ButtonPushedFcn',@(src, event) goToXYZ());
    
    % === Q20: Pen controls ===
    penBtn = uibutton(fig,'Text','Pen: Up', ...
        'Position',[680, 80, 90, 24], 'ButtonPushedFcn', @(~,~) togglePen());

    uibutton(fig,'Text','Clear Path', ...
        'Position',[780, 80, 90, 24], 'ButtonPushedFcn', @(~,~) clearPath());

    


    % --- Play/Pause Buttons ---
    uibutton(fig,'Text','Play','Position',[680, 50, 60, 22], ...
        'ButtonPushedFcn',@(src, event) startRecording());
    uibutton(fig,'Text','Pause','Position',[750, 50, 60, 22], ...
        'ButtonPushedFcn',@(src, event) stopRecording());

    % --- Elapsed time UI (Q13) ---
    uilabel(fig,'Position',[840, 50, 70, 22],'Text','Elapsed:');
    elapsedText = uieditfield(fig,'text','Position',[905, 50, 80, 22], ...
        'Editable','off','Value','00:00');

    % --- Timer state (Q13) ---
    t0 = [];
    tmr = [];

    % --- Writer state (Q14) ---
    isWriterOpen  = false;
    framesWritten = 0;

    % === Q15: color helper (nested) ===
    function c = colorFromLoad(s)
        if s >= 0.80
            c = [1 0 0];
        elseif s >= 0.60
            c = [1 0.55 0];
        else
            c = [0 0.447 0.741];
        end
    end

    function markInvalid(field, tf)
        if tf
            field.BackgroundColor = [1 0.9 0.9];  % light red
            field.FontWeight      = 'bold';
        else
            field.BackgroundColor = [1 1 1];      % white (default)
            field.FontWeight      = 'normal';
        end
    end

    % --- Initial Update ---
    updateArm();

    % ================== Nested functions ==================

    % --- Forward Kinematics & Plot ---
    function updateArm()
        theta1 = deg2rad(baseKnob.Value);     % base yaw φ
        theta2 = deg2rad(shoulderKnob.Value); % shoulder pitch
        theta3 = deg2rad(elbowKnob.Value);    % elbow pitch

        % Update Angle Displays
        baseAngle.Value     = baseKnob.Value;
        shoulderAngle.Value = shoulderKnob.Value;
        elbowAngle.Value    = elbowKnob.Value;

        % FK
        x0=0; y0=0; 
        x1 = L1*cos(theta2)*cos(theta1);
        y1 = L1*cos(theta2)*sin(theta1);
        z1 = L1*sin(theta2);

        x2 = x1 + L2*cos(theta2+theta3)*cos(theta1);
        y2 = y1 + L2*cos(theta2+theta3)*sin(theta1);
        z2 = z1 + L2*sin(theta2+theta3);

        % Color-coded plotting (Q15)
        limSh = max(abs(shoulderKnob.Limits));
        limEl = max(abs(elbowKnob.Limits));
        loadSh = min(1, abs(shoulderKnob.Value)/limSh);
        loadEl = min(1, abs(shoulderKnob.Value + elbowKnob.Value)/limEl);

        c1 = colorFromLoad(loadSh);
        c2 = colorFromLoad(loadEl);

        cla(ax); hold(ax,'on');
        plot3(ax,[0 x1],[0 y1],[0 z1],'LineWidth',4,'Color',c1);       % Link 1
        plot3(ax,[x1 x2],[y1 y2],[z1 z2],'LineWidth',4,'Color',c2);    % Link 2
        
        % End-effector marker + label
        plot3(ax,x2,y2,z2,'o','MarkerSize',6,'MarkerFaceColor','k','MarkerEdgeColor','k');

        % --- Dynamic labels (Q17): re-create each frame (cla deletes prior ones)
        dx = 2; dy = 2; dz = 4;  % small offset to avoid overlap
        text(ax, x1+dx, y1+dy, z1+dz, ...
            sprintf('Joint 1 (%.1f, %.1f, %.1f)', x1, y1, z1), ...
            'FontSize',10, 'BackgroundColor','w', 'Margin',1, ...
            'HorizontalAlignment','left', 'VerticalAlignment','bottom');

        text(ax, x2+dx, y2+dy, z2+dz, ...
            sprintf('End Effector (%.1f, %.1f, %.1f)', x2, y2, z2), ...
            'FontSize',10, 'Color',[0 0 1], 'BackgroundColor','w', 'Margin',1, ...
            'HorizontalAlignment','left');    
        
       

        hold(ax,'off');
        
        % === Top-Down view (XY projection) ===
        cla(axTop); hold(axTop,'on');

        % Links projected to XY
        plot(axTop, [x0 x1 x2], [y0 y1 y2], '-o', 'LineWidth', 3, 'MarkerSize', 5);

      

        % End-effector marker
        plot(axTop, x2, y2, 'o', 'MarkerFaceColor', 'k', 'MarkerEdgeColor', 'k');

        % Optional: reach circle and base heading arrow
        th = linspace(0, 2*pi, 200);
        plot(axTop, (L1+L2)*cos(th), (L1+L2)*sin(th), 'k:');
        ux = (L1+L2)*0.2*cos(theta1);
        uy = (L1+L2)*0.2*sin(theta1);
        quiver(axTop, 0, 0, ux, uy, 0, 'MaxHeadSize', 2);

        hold(axTop,'off');


        
        % Append current EE point if pen is down
        if penDown
            if isempty(pathX) || hypot(hypot(x2 - pathX(end), y2 - pathY(end)), z2 - pathZ(end)) > 1e-3
                pathX(end+1) = x2;  pathY(end+1) = y2;  pathZ(end+1) = z2;
            end
        end

        % === Re-plot trajectory AFTER plotting robot arm ===
        if ~isempty(pathX)
            hold(ax, 'on');
            plot3(ax,  pathX, pathY, pathZ, '-', 'LineWidth', 2, 'Color', [0.10 0.60 1]);
            hold(axTop, 'on');
            plot( axTop, pathX, pathY,       '-', 'LineWidth', 2, 'Color', [0.10 0.60 1]);
        end

       
              
              
               


        % Record (1080p)
        if recording && isWriterOpen
            fr  = getframe(ax);
            img = frame2im(fr);
            img = imresize(img,[1080 1920]);
            writeVideo(v,img);
            framesWritten = framesWritten + 1;
        end

        % Q16: keep manual fields in sync with knobs
        if exist('baseEdit','var') && isvalid(baseEdit)
            baseEdit.Value = baseKnob.Value;
            shEdit.Value   = shoulderKnob.Value;
            elEdit.Value   = elbowKnob.Value;
        end
    end

    % --- IK: respects base knob ---
    function goToXYZ()
        try
            % --- reset any previous highlights ---
            if exist('markInvalid','file') || exist('markInvalid','var')
                markInvalid(xField,false); markInvalid(yField,false); markInvalid(zField,false);
            end

            % ===== 1) empty / non-numeric / non-finite =====
            badX = isempty(xField.Value) || isnan(xField.Value);
            badY = isempty(yField.Value) || isnan(yField.Value);
            badZ = isempty(zField.Value) || isnan(zField.Value);

            if badX || badY || badZ
                if badX, markInvalid(xField,true); end
                if badY, markInvalid(yField,true); end
                if badZ, markInvalid(zField,true); end
                uialert(fig,'Please enter valid numeric values for X, Y, and Z.','Invalid Input');
                return;
            end

            % Pull values (now valid)
            x = xField.Value;  y = yField.Value;  z = zField.Value;

            % ===== 2) workspace bounds =====
            if ~(x>=-100 && x<=100 && y>=-100 && y<=100 && z>=0 && z<=100)
                uialert(fig,'Target outside workspace limits.','Invalid Input');
                return;
            end

            % ===== 3) reach check =====
            phi = deg2rad(baseKnob.Value);  c = cos(phi);  s = sin(phi);
            xp =  c*x + s*y;
            zp =  z;
            rho  = hypot(xp, zp);
            Rmax = L1 + L2;
            Rmin = abs(L1 - L2);
            if ~(rho >= Rmin-1e-9 && rho <= Rmax+1e-9)
                uialert(fig,'Target out of reach for the current base angle.','Out of Reach');
                return;
            end

            % IK (elbow-up)
            D  = (xp^2 + zp^2 - L1^2 - L2^2) / (2*L1*L2);
            D  = max(-1, min(1, D));  % clip to safe range
            th3 = acos(D);
            k1 = L1 + L2*cos(th3);
            k2 = L2*sin(th3);
            th2 = atan2(zp, xp) - atan2(k2, k1);

            shoulderKnob.Value = rad2deg(th2);
            elbowKnob.Value    = rad2deg(th3);
            updateArm();

        catch ME
            uialert(fig, ['Error while computing inverse kinematics: ' ME.message], 'IK Error');
        end
    end

               

    % === Q16: Apply angles typed in the fields ===
    function setAnglesFromFields()
        b = min(max(baseEdit.Value,     baseKnob.Limits(1)),     baseKnob.Limits(2));
        s = min(max(shEdit.Value,       shoulderKnob.Limits(1)), shoulderKnob.Limits(2));
        e = min(max(elEdit.Value,       elbowKnob.Limits(1)),    elbowKnob.Limits(2));

        baseEdit.Value = b;  shEdit.Value = s;  elEdit.Value = e;

        baseKnob.Value     = b;
        shoulderKnob.Value = s;
        elbowKnob.Value    = e;
        updateArm();
    end
    
    % === Q20 helpers ===
    function togglePen()
        penDown = ~penDown;
        penBtn.Text = sprintf('Pen: %s', tern(penDown,'Down','Up'));
    end
    
    % === UPDATED Q20 clearPath (Step 3) ===
    function clearPath()
        pathX = []; pathY = []; pathZ = [];
        updateArm();   % Redraw without any path
    end
    
    function s = tern(cond,a,b)
        if cond, s=a; else, s=b; end
    end

    
    % --- Timer formatter (Q13) ---
    function s = fmtmmss(tsec)
        m = floor(tsec/60); ssec = floor(mod(tsec,60));
        s = sprintf('%02d:%02d', m, ssec);
    end

    % --- Timer callback (Q13) ---
    function updateElapsed()
        if ~isempty(t0)
            elapsedText.Value = fmtmmss(toc(t0));
        end
    end

    % --- Start Video Recording ---
    function startRecording()
        if ~recording
            recording = true;
            if ~isWriterOpen
                try
                    open(v);
                    isWriterOpen  = true;
                    framesWritten = 0;
                catch ME
                    recording = false;
                    uialert(fig,['Video open failed: ' ME.message],'Error');
                    return;
                end
            end
            t0 = tic;
            if isempty(tmr) || ~isvalid(tmr)
                tmr = timer('ExecutionMode','fixedSpacing','Period',0.2, ...
                            'TimerFcn',@(~,~) updateElapsed());
            end
            start(tmr);
        end
    end

    % --- Stop Video Recording ---
    function stopRecording()
        if recording
            recording = false;

            if isWriterOpen && framesWritten == 0
                try
                    fr  = getframe(ax);
                    img = frame2im(fr);
                    img = imresize(img,[1080 1920]);
                    writeVideo(v,img);
                    framesWritten = 1;
                catch
                    img = zeros(1080,1920,3,'uint8');
                    writeVideo(v,img);
                    framesWritten = 1;
                end
            end

            if isWriterOpen
                try, close(v); catch ME
                    uialert(fig,['Video close failed: ' ME.message],'Error');
                end
                isWriterOpen = false;
            end

            if ~isempty(tmr) && isvalid(tmr)
                stop(tmr);
            end
        end
    end
end

#include "window_controller.hpp"
#include "../../global/constants.hpp"
#include <iostream>
#include <sstream>
#include <stdexcept>
#include <glm/glm.hpp>
#include <glm/vec3.hpp>

namespace window
{
    void window_controller::onFramebufferResize(GLFWwindow* window, int width, int height) {
        window_controller::getInstance().applyFramebufferSize(width, height);
    }

    void window_controller::applyFramebufferSize(int width, int height) {
        if (width == 0 || height == 0) {  // Handle minimizing
            return;
        }
        framebufferWidth = width;
        framebufferHeight = height;
        glViewport(0, 0, width, height);
        camera.updateViewport(float(width) / float(height));
    }

	graphics::camera window::window_controller::camera = graphics::camera({ 0,3,4 }, { 0,3,0 });

	void window_controller::handleInput()
	{
		inputController.adjustParametersUsingInput(camera);
	}

	window_controller& window::window_controller::getInstance()
	{
		static window_controller instance;
		return instance;
	}

	window_controller::window_controller()
	{
		if (!glfwInit())
		{
			throw std::runtime_error("Failed to initialize GLFW");
		}
		glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 3);
		glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 3);
		glfwWindowHint(GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE);
		//glfwWindowHint(GLFW_TRANSPARENT_FRAMEBUFFER, GLFW_TRUE);
		window = glfwCreateWindow(SCR_WIDTH, SCR_HEIGHT, "Fluid Simulator", NULL, NULL);
		if (window == NULL)
		{
			glfwTerminate();
			throw std::runtime_error("Failed to create GLFW window");
		}

		glfwMakeContextCurrent(window);
		if (!gladLoadGLLoader((GLADloadproc)glfwGetProcAddress))
		{
			glfwTerminate();
			throw std::runtime_error("Failed to initialize GLAD");
		}

		fpsLastTime = glfwGetTime();
		fpsFrameCount = 0;
		inputController.setWindow(window);

		glfwSetWindowUserPointer(window, &inputController);
		glfwSetKeyCallback(window, inputController.handleUserInput);
		glfwSetCursorPosCallback(window, input_controller::mouse_callback);
		glfwSetMouseButtonCallback(window, input_controller::mouse_button_callback);
		glfwSetFramebufferSizeCallback(window, &window_controller::onFramebufferResize);

		int width = 0, height = 0;
		glfwGetFramebufferSize(window, &width, &height);
		applyFramebufferSize(width, height);
	}

	void window_controller::draw()
	{
		swapBuffers();
		pollEventsAndHandleInput();
	}

	window_controller::~window_controller()
	{
		glfwTerminate();
	}

	void window_controller::fpsCounter()
	{
		double fpsCurrentTime = glfwGetTime();
		double delta = fpsCurrentTime - fpsLastTime;
		if (delta >= 1.0)
		{
			double fps = double(fpsFrameCount) / delta;
			std::stringstream ss;
			ss << "Fluid Simulator " << " [" << fps << " FPS]";

			glfwSetWindowTitle(window, ss.str().c_str());
			fpsLastTime = fpsCurrentTime;
			fpsFrameCount = 1;
		}
		else
		{
			fpsFrameCount++;
		}
	}


}
